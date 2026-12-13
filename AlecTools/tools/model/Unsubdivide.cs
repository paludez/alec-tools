// Unsubdivide engine, compiled in memory by tools/model/unsubdivide.ms (Roslyn, once per session).
// Load() reads a mesh and finds how many Catmull-Clark (TurboSmooth) levels it holds; Solve(levels) rebuilds the low-poly cage
// of that many levels and fits its vertices so that TurboSmooth on it gives back the mesh (rules: docs/verified/turbosmooth.md).
// Broken spots (cuts, welds, deleted edges) are left out of the pattern and closed with one polygon each from the coarse
// vertices around them; the fit ignores the fine vertices whose rule depends on them.
// A closed mesh reads two ways (old vertices and face points swap places): both are built, and the one whose fit is closer to the
// mesh is used first; UseReading switches.
// Faces come in as sizes + flat 1-based corners; the result goes out as a fan of triangles with edge visibility, 1-based, and per
// triangle corner the original corner its map values come from (the old vertex's corner in the child face of that coarse face).
using System;
using System.Collections.Generic;
using System.Diagnostics;

public static class AlecUnsubdivideEngine
{
    const int V = 0, E = 1, F = 2;
    static readonly int[] Pattern = { V, E, F, E };   // the corners of a child quad, from its old vertex around
    const int MaxLevels = 6;
    const int MaxIterations = 300;
    const double MinUsed = 0.8;   // a level needs this share of the finer faces inside rebuilt coarse faces

    class Mesh
    {
        public int NV;
        public int[] Start;   // face i: corners Start[i] .. Start[i + 1] - 1
        public int[] Corner;
        public int[] Mat, Sg;
        public int[] Src;     // per corner: the corner of the finer mesh it came from (null on the original)
        public int NF { get { return Start.Length - 1; } }
    }

    // one level down: the coarse mesh found in the finer one, and S, the TurboSmooth step from coarse to fine as sparse rows
    class Level
    {
        public Mesh Coarse;
        public int GoodFaces;                      // coarse faces 0 .. GoodFaces - 1 were found, the rest close broken spots
        public int[] FineOfCoarse;                 // the fine vertex each coarse vertex was (its V point)
        public bool[] HasRow;                      // per fine vertex: its rule is known (not in or next to a broken spot)
        public int[] RowStart, Col; public double[] W;
        public int[] TStart, TCol; public double[] TW;  // S transposed
    }

    static double[] source;   // the original positions, xyz flat
    static List<Level>[] readings = { new List<Level>(), new List<Level>() };   // the levels of the plain and the swapped reading
    static List<Level> levels;                                                // the reading in use

    public static double[] OutPos;
    public static int[] OutTris, OutTriMat, OutTriSg, OutEdgeVis, OutBroken, OutTriSrc;
    public static double Deviation;
    public static int SourceFaces, CoarseFaces;
    public static long LoadMs;
    static List<Level> solvedLevels;   // the reading and level count the Out* fields hold (null: none since Load)
    static int solvedN;
    public static bool CanSwap, Swapped;   // the mesh reads two ways; the swapped reading is in use

    // the mesh; both readings built, the one whose 1-level fit is closer used; gives how many levels it allows (0: no pattern)
    public static int Load(double[] pos, int[] sizes, int[] corners, int[] mats, int[] sgs)
    {
        var clock = Stopwatch.StartNew();
        source = pos;
        solvedLevels = null;
        var m = new Mesh { NV = pos.Length / 3, Start = new int[sizes.Length + 1], Corner = new int[corners.Length], Mat = mats, Sg = sgs };
        for (int i = 0; i < sizes.Length; i++) m.Start[i + 1] = m.Start[i] + sizes[i];
        for (int i = 0; i < corners.Length; i++) m.Corner[i] = corners[i] - 1;
        SourceFaces = m.NF;
        for (int w = 0; w < 2; w++) Chain(m, w == 1, readings[w]);
        CanSwap = readings[1].Count > 0 && (readings[0].Count == 0 || !Same(readings[0][0], readings[1][0]));
        bool swap = CanSwap && readings[0].Count == 0;
        if (CanSwap && !swap)
        {
            UseReading(false); Solve(1);
            double plain = Deviation;
            UseReading(true); Solve(1);
            swap = Deviation < plain * 0.99;
        }
        int n = UseReading(swap);
        LoadMs = clock.ElapsedMilliseconds;
        return n;
    }

    // the plain or the swapped reading in use; gives how many levels it allows
    public static int UseReading(bool swapped)
    {
        Swapped = swapped && CanSwap;
        levels = readings[Swapped ? 1 : 0];
        return levels.Count;
    }

    // the levels under m, one after the other; swap: the first one with old vertices and face points swapped
    static void Chain(Mesh m, bool swap, List<Level> into)
    {
        into.Clear();
        while (into.Count < MaxLevels)
        {
            var lv = Unsubdivide(m, swap && into.Count == 0);
            if (lv == null) break;
            into.Add(lv);
            m = lv.Coarse;
        }
    }

    static bool Same(Level a, Level b)
    {
        if (a.FineOfCoarse.Length != b.FineOfCoarse.Length) return false;
        for (int i = 0; i < a.FineOfCoarse.Length; i++) if (a.FineOfCoarse[i] != b.FineOfCoarse[i]) return false;
        return true;
    }

    // the cage of n levels, fitted; fills the Out* fields (OutBroken: the 1-based faces that close broken spots) and Deviation
    // (largest distance of TurboSmooth on it from the original, broken spots left out); nothing to do when they already hold it
    public static void Solve(int n)
    {
        if (levels == solvedLevels && n == solvedN) return;
        var lv = levels[n - 1];
        var coarse = lv.Coarse;
        CoarseFaces = coarse.NF;
        OutBroken = new int[coarse.NF - lv.GoodFaces];
        for (int i = 0; i < OutBroken.Length; i++) OutBroken[i] = lv.GoodFaces + i + 1;
        var x = new double[coarse.NV * 3];
        for (int c = 0; c < coarse.NV; c++)
        {
            int v = c;
            for (int k = n - 1; k >= 0; k--) v = levels[k].FineOfCoarse[v];
            for (int a = 0; a < 3; a++) x[c * 3 + a] = source[v * 3 + a];
        }
        var mask = Trusted(n);
        var fwd = Buffers(n, false);
        Fit(x, n, mask, fwd);
        var fine = Apply(x, n, fwd);
        double dev = 0;
        for (int i = 0; i < fine.Length; i += 3)
        {
            if (!mask[i / 3]) continue;
            double dx = fine[i] - source[i], dy = fine[i + 1] - source[i + 1], dz = fine[i + 2] - source[i + 2];
            dev = Math.Max(dev, Math.Sqrt(dx * dx + dy * dy + dz * dz));
        }
        Deviation = dev;
        OutPos = x;
        Triangulate(coarse, Sources(n));
        solvedLevels = levels;
        solvedN = n;
    }

    // per original vertex: TurboSmooth n times gives it by a known rule all the way down from the cage
    static bool[] Trusted(int n)
    {
        bool[] t = null;
        for (int k = n - 1; k >= 0; k--)
        {
            var lv = levels[k];
            var next = new bool[lv.HasRow.Length];
            for (int r = 0; r < next.Length; r++)
            {
                bool ok = lv.HasRow[r];
                for (int j = lv.RowStart[r]; j < lv.RowStart[r + 1] && ok; j++) ok = t == null || t[lv.Col[j]];
                next[r] = ok;
            }
            t = next;
        }
        return t;
    }

    // classification and coarse topology

    // edge keys hashed with a multiply: long's own hash (high ^ low) puts neighbor edges in the same few buckets
    class LongKeys : IEqualityComparer<long>
    {
        public bool Equals(long a, long b) { return a == b; }
        public int GetHashCode(long x) { return (int)((ulong)(x * unchecked((long)0x9E3779B97F4A7C15UL)) >> 32); }
    }

    static readonly LongKeys Keys = new LongKeys();

    static long Key(int a, int b) { return a < b ? ((long)a << 32) | (uint)b : ((long)b << 32) | (uint)a; }

    static long Dir(int a, int b) { return ((long)a << 32) | (uint)b; }

    // the coarse level under m, or null when m is not (mostly) one Catmull-Clark step of a mesh; swap: see Classify
    static Level Unsubdivide(Mesh m, bool swap)
    {
        int nf = m.NF;
        if (nf == 0) return null;
        var edgeFaces = new Dictionary<long, List<int>>(Keys);
        for (int f = 0; f < nf; f++)
        {
            int s = m.Start[f], n = m.Start[f + 1] - s;
            for (int k = 0; k < n; k++)
            {
                long key = Key(m.Corner[s + k], m.Corner[s + (k + 1) % n]);
                List<int> list;
                if (!edgeFaces.TryGetValue(key, out list)) edgeFaces[key] = list = new List<int>(2);
                list.Add(f);
            }
        }
        var border = new bool[m.NV];
        var valence = new int[m.NV];
        foreach (var kv in edgeFaces)
        {
            if (kv.Value.Count > 2) return null;
            int a = (int)(kv.Key >> 32), b = (int)(kv.Key & 0xffffffff);
            valence[a]++; valence[b]++;
            if (kv.Value.Count == 1) border[a] = border[b] = true;
        }
        var label = Classify(m, edgeFaces, border, valence, swap);
        return Build(m, label, border, valence);
    }

    // a label a vertex can take: F points are inside, E points have 4 edges (3 on a border)
    static bool Allowed(int v, int l, bool[] border, int[] valence)
    {
        if (l == F) return !border[v];
        if (l == E) return valence[v] == (border[v] ? 3 : 4);
        return true;
    }

    // the first rotation t in t0..t1 that puts Pattern on quad f (corner k gets Pattern[(k + t) % 4]) agreeing with the labels
    // so far; -1 when none (or f is not a quad)
    static int Rotation(Mesh m, int[] label, bool[] border, int[] valence, int f, int t0, int t1)
    {
        int s = m.Start[f];
        if (m.Start[f + 1] - s != 4) return -1;
        for (int t = t0; t <= t1; t++)
        {
            bool fits = true;
            for (int k = 0; k < 4 && fits; k++)
            {
                int v = m.Corner[s + k], want = Pattern[(k + t) % 4];
                fits = (label[v] < 0 || label[v] == want) && Allowed(v, want, border, valence);
            }
            if (fits) return t;
        }
        return -1;
    }

    // V / E / F for every vertex it can be told for, piece by piece: from the seed quad's four rotations, the one that labels the
    // most quads wins (among those within 10 % of it, the one with the most odd-valence vertices as V: on a closed mesh V and F
    // can swap). swap: the winner's V / F swap (two rotations on) when it is as good. Quads that fit no rotation are broken: the
    // labels do not spread through them
    static int[] Classify(Mesh m, Dictionary<long, List<int>> edgeFaces, bool[] border, int[] valence, bool swap)
    {
        var label = new int[m.NV];
        for (int i = 0; i < m.NV; i++) label[i] = -1;
        var done = new bool[m.NF];
        var stamp = new int[m.NF];
        int mark = 0;
        var changed = new List<int>();
        var reached = new List<int>();
        var good = new int[4];
        var odd = new int[4];
        for (int seed = 0; seed < m.NF; seed++)
        {
            if (done[seed] || m.Start[seed + 1] - m.Start[seed] != 4) continue;
            for (int r = 0; r < 4; r++)
            {
                changed.Clear(); reached.Clear();
                good[r] = Spread(m, edgeFaces, label, border, valence, stamp, ++mark, seed, r, changed, reached);
                odd[r] = 0;
                foreach (int v in changed)
                {
                    if (valence[v] != (border[v] ? 3 : 4)) odd[r] += label[v] == V ? 1 : label[v] == F ? -1 : 0;
                    label[v] = -1;
                }
            }
            int best = Best(good, odd);
            if (best < 0) { done[seed] = true; continue; }
            if (swap && good[(best + 2) % 4] * 10 >= good[best] * 9) best = (best + 2) % 4;
            changed.Clear(); reached.Clear();
            Spread(m, edgeFaces, label, border, valence, stamp, ++mark, seed, best, changed, reached);
            foreach (int f in reached) done[f] = true;
        }
        return label;
    }

    // the rotation that labels the most quads; among those within 10 % of it, the one with the most odd-valence vertices as V
    static int Best(int[] good, int[] odd)
    {
        int most = 0;
        for (int r = 0; r < 4; r++) most = Math.Max(most, good[r]);
        if (most == 0) return -1;
        int best = -1;
        for (int r = 0; r < 4; r++)
            if (good[r] * 10 >= most * 9 && (best < 0 || odd[r] > odd[best] || (odd[r] == odd[best] && good[r] > good[best]))) best = r;
        return best;
    }

    // labels from the seed quad (its corner 0 at Pattern[r]) across shared edges; a quad that fits no rotation stops the spread.
    // Newly labeled vertices go to changed, faces seen to reached; gives how many quads were labeled
    static int Spread(Mesh m, Dictionary<long, List<int>> edgeFaces, int[] label, bool[] border, int[] valence, int[] stamp, int mark,
        int seed, int r, List<int> changed, List<int> reached)
    {
        int good = 0;
        var queue = new Queue<int>();
        stamp[seed] = mark;
        queue.Enqueue(seed);
        while (queue.Count > 0)
        {
            int f = queue.Dequeue();
            reached.Add(f);
            int rot = f == seed ? Rotation(m, label, border, valence, f, r, r) : Rotation(m, label, border, valence, f, 0, 3);
            if (rot < 0) continue;
            good++;
            int s = m.Start[f];
            for (int k = 0; k < 4; k++)
            {
                int v = m.Corner[s + k];
                if (label[v] < 0) { label[v] = Pattern[(k + rot) % 4]; changed.Add(v); }
            }
            for (int k = 0; k < 4; k++)
                foreach (int g in edgeFaces[Key(m.Corner[s + k], m.Corner[s + (k + 1) % 4])])
                    if (stamp[g] != mark) { stamp[g] = mark; queue.Enqueue(g); }
        }
        return good;
    }

    // a quad whose four corners are labeled in the pattern
    static bool Fits(Mesh m, int[] label, bool[] border, int[] valence, int f)
    {
        if (m.Start[f + 1] - m.Start[f] != 4) return false;
        for (int k = 0; k < 4; k++) if (label[m.Corner[m.Start[f] + k]] < 0) return false;
        return Rotation(m, label, border, valence, f, 0, 3) >= 0;
    }

    // one coarse face per F point whose ring of child quads (f, e, v, e') is whole, chained e -> e'; the corners are the v, the
    // E points sit on the coarse edges between them. Null when these hold less than MinUsed of the faces. Then the broken spots
    // are closed and the coarse vertices no face uses are dropped
    static Level Build(Mesh m, int[] label, bool[] border, int[] valence)
    {
        var around = new Dictionary<int, List<int>>();   // F point -> its child quads
        for (int f = 0; f < m.NF; f++)
        {
            if (!Fits(m, label, border, valence, f)) continue;
            for (int k = 0; k < 4; k++)
            {
                int v = m.Corner[m.Start[f] + k];
                if (label[v] != F) continue;
                List<int> list;
                if (!around.TryGetValue(v, out list)) around[v] = list = new List<int>(4);
                list.Add(f);
            }
        }
        var cornerOf = new int[m.NV];   // per fine vertex: one corner at it
        for (int i = 0; i < m.Corner.Length; i++) cornerOf[m.Corner[i]] = i;
        var coarseOf = new int[m.NV];
        var fineOf = new List<int>();
        for (int v = 0; v < m.NV; v++) coarseOf[v] = label[v] == V ? AddIndex(fineOf, v) : -1;
        var start = new List<int> { 0 };
        var corners = new List<int>();
        var srcs = new List<int>();    // per coarse corner: the fine corner of its old vertex in the child quad
        var sides = new List<int>();   // per coarse corner: the E point on the edge to the next corner (-1 on a closing face)
        var mats = new List<int>();
        var sgs = new List<int>();
        var faceFine = new List<int>();
        int used = 0;
        foreach (var kv in around)
        {
            if (kv.Value.Count != valence[kv.Key] || !Ring(m, kv.Key, kv.Value, coarseOf, corners, srcs, sides)) continue;
            start.Add(corners.Count);
            mats.Add(Majority(kv.Value, m.Mat));
            sgs.Add(Majority(kv.Value, m.Sg));
            faceFine.Add(kv.Key);
            used += kv.Value.Count;
        }
        if (faceFine.Count == 0 || used < MinUsed * m.NF) return null;
        int goodFaces = faceFine.Count;
        Close(start, corners, sides, mats, sgs, border);
        for (int i = srcs.Count; i < corners.Count; i++) srcs.Add(cornerOf[fineOf[corners[i]]]);
        var usedV = new bool[fineOf.Count];
        foreach (int c in corners) usedV[c] = true;
        var newIndex = new int[fineOf.Count];
        var kept = new List<int>();
        for (int i = 0; i < fineOf.Count; i++) newIndex[i] = usedV[i] ? AddIndex(kept, fineOf[i]) : -1;
        for (int i = 0; i < corners.Count; i++) corners[i] = newIndex[corners[i]];
        var coarse = new Mesh { NV = kept.Count, Start = start.ToArray(), Corner = corners.ToArray(), Mat = mats.ToArray(), Sg = sgs.ToArray(), Src = srcs.ToArray() };
        var lv = new Level { Coarse = coarse, GoodFaces = goodFaces, FineOfCoarse = kept.ToArray() };
        return Operator(lv, m.NV, faceFine, sides) ? lv : null;
    }

    // the ring of child quads around F point fp in order: its corners and sides added to the lists; false (nothing added) when
    // the ring is not whole
    static bool Ring(Mesh m, int fp, List<int> quads, int[] coarseOf, List<int> corners, List<int> srcs, List<int> sides)
    {
        var next = new Dictionary<int, int>();   // e -> child quad
        foreach (int q in quads)
        {
            int s = m.Start[q], k = 0;
            while (m.Corner[s + k] != fp) k++;
            int ea = m.Corner[s + (k + 1) % 4];
            if (next.ContainsKey(ea)) return false;
            next[ea] = q;
        }
        int e0 = -1;
        foreach (var p in next) { e0 = p.Key; break; }
        int e = e0, count = 0, mark = corners.Count;
        bool whole = true;
        do
        {
            int q;
            if (!next.TryGetValue(e, out q)) { whole = false; break; }
            int s = m.Start[q], k = 0;
            while (m.Corner[s + k] != fp) k++;
            corners.Add(coarseOf[m.Corner[s + (k + 2) % 4]]);
            srcs.Add(s + (k + 2) % 4);
            e = m.Corner[s + (k + 3) % 4];
            sides.Add(e);
            count++;
        } while (e != e0 && count <= quads.Count);
        if (whole && e == e0 && count == quads.Count && count >= 3) return true;
        corners.RemoveRange(mark, corners.Count - mark);
        srcs.RemoveRange(mark, srcs.Count - mark);
        sides.RemoveRange(mark, sides.Count - mark);
        return false;
    }

    // closes the broken spots: the open coarse edges, reversed, are walked into loops (split where a vertex comes back). A loop of
    // edges that are not on the mesh's own border (their E point is not a border vertex) becomes one polygon; in a loop that is
    // partly border, each run of such edges becomes a polygon closed by a new border edge from its last vertex to its first
    static void Close(List<int> start, List<int> corners, List<int> sides, List<int> mats, List<int> sgs, bool[] border)
    {
        int nf = start.Count - 1;
        var faceOf = new Dictionary<long, int>(Keys);   // directed coarse edge -> its face
        var edges = new HashSet<long>(Keys);
        for (int f = 0; f < nf; f++)
            for (int i = start[f]; i < start[f + 1]; i++)
            {
                int b = corners[i + 1 < start[f + 1] ? i + 1 : start[f]];
                faceOf[Dir(corners[i], b)] = f;
                edges.Add(Key(corners[i], b));
            }
        var outs = new Dictionary<int, List<long>>();   // per vertex: open edges reversed, packed (to << 1 | broken)
        for (int f = 0; f < nf; f++)
            for (int i = start[f]; i < start[f + 1]; i++)
            {
                int a = corners[i], b = corners[i + 1 < start[f + 1] ? i + 1 : start[f]];
                if (faceOf.ContainsKey(Dir(b, a))) continue;
                List<long> list;
                if (!outs.TryGetValue(b, out list)) outs[b] = list = new List<long>(2);
                list.Add(((long)a << 1) | (border[sides[i]] ? 0L : 1L));
            }
        var path = new List<int>();
        var broken = new List<bool>();   // broken[j]: the edge path[j] -> path[j + 1]
        var pos = new Dictionary<int, int>();
        foreach (int v0 in new List<int>(outs.Keys))
            while (outs[v0].Count > 0)
            {
                path.Clear(); broken.Clear(); pos.Clear();
                path.Add(v0); pos[v0] = 0;
                int cur = v0;
                while (true)
                {
                    List<long> list;
                    if (!outs.TryGetValue(cur, out list) || list.Count == 0) break;
                    long h = list[list.Count - 1];
                    list.RemoveAt(list.Count - 1);
                    int to = (int)(h >> 1), i;
                    broken.Add((h & 1) == 1);
                    if (pos.TryGetValue(to, out i))
                    {
                        Fill(path.GetRange(i, path.Count - i), broken.GetRange(i, broken.Count - i), start, corners, sides, mats, sgs, faceOf, edges);
                        for (int j = i + 1; j < path.Count; j++) pos.Remove(path[j]);
                        path.RemoveRange(i + 1, path.Count - i - 1);
                        broken.RemoveRange(i, broken.Count - i);
                        cur = to;
                        if (path.Count == 1) break;
                    }
                    else { pos[to] = path.Count; path.Add(to); cur = to; }
                }
            }
    }

    // one loop of open edges: all broken, one polygon; else one polygon per run of broken edges between border edges
    static void Fill(List<int> loop, List<bool> broken, List<int> start, List<int> corners, List<int> sides, List<int> mats,
        List<int> sgs, Dictionary<long, int> faceOf, HashSet<long> edges)
    {
        int n = loop.Count, first = broken.IndexOf(false);
        if (first < 0) { AddFill(loop, start, corners, sides, mats, sgs, faceOf, edges); return; }
        var run = new List<int>();
        for (int j = 1; j <= n; j++)
        {
            int at = (first + j) % n;
            if (broken[at])
            {
                if (run.Count == 0) run.Add(loop[at]);
                run.Add(loop[(at + 1) % n]);
            }
            else if (run.Count > 0)
            {
                if (!edges.Contains(Key(run[0], run[run.Count - 1]))) AddFill(run, start, corners, sides, mats, sgs, faceOf, edges);
                run = new List<int>();
            }
        }
    }

    // a closing polygon, with the material ID and smoothing group of the face across its first edge
    static void AddFill(List<int> poly, List<int> start, List<int> corners, List<int> sides, List<int> mats, List<int> sgs,
        Dictionary<long, int> faceOf, HashSet<long> edges)
    {
        if (poly.Count < 3) return;
        int across = faceOf[Dir(poly[1], poly[0])];
        mats.Add(mats[across]);
        sgs.Add(sgs[across]);
        for (int k = 0; k < poly.Count; k++)
        {
            corners.Add(poly[k]);
            sides.Add(-1);
            edges.Add(Key(poly[k], poly[(k + 1) % poly.Count]));
        }
        start.Add(corners.Count);
    }

    static int AddIndex(List<int> list, int v) { list.Add(v); return list.Count - 1; }

    static int Majority(List<int> faces, int[] values)
    {
        var counts = new Dictionary<int, int>();
        int best = values[faces[0]], bestCount = 0;
        foreach (int f in faces)
        {
            int c;
            counts.TryGetValue(values[f], out c);
            counts[values[f]] = ++c;
            if (c > bestCount) { bestCount = c; best = values[f]; }
        }
        return best;
    }

    // the TurboSmooth step as weights: each fine vertex (V, E or F point) from the coarse vertices, on the whole cage (closing
    // faces too); only the rows of fine vertices whose rule touches no closing face are kept. False when a coarse edge has more
    // than two faces
    static bool Operator(Level lv, int fineCount, List<int> faceFine, List<int> sides)
    {
        var c = lv.Coarse;
        var rows = new Rows(fineCount);
        var edgeOf = new Dictionary<long, int>(Keys);
        var ends = new List<int[]>();
        var edgeFaces = new List<List<int>>();
        var edgeFine = new List<int>();   // the E point of each coarse edge: -1 none, -2 two different ones
        var vertFaces = new List<int>[c.NV];
        var vertEdges = new List<int>[c.NV];
        for (int v = 0; v < c.NV; v++) { vertFaces[v] = new List<int>(); vertEdges[v] = new List<int>(); }
        for (int f = 0; f < c.NF; f++)
        {
            int s = c.Start[f], n = c.Start[f + 1] - s;
            if (f < lv.GoodFaces)
            {
                rows.Begin(faceFine[f]);
                for (int k = 0; k < n; k++) rows.Add(c.Corner[s + k], 1.0 / n);
                rows.End();
            }
            for (int k = 0; k < n; k++)
            {
                int a = c.Corner[s + k], b = c.Corner[s + (k + 1) % n], e = sides[s + k];
                vertFaces[a].Add(f);
                long key = Key(a, b);
                int ei;
                if (!edgeOf.TryGetValue(key, out ei))
                {
                    edgeOf[key] = ei = ends.Count;
                    ends.Add(new[] { a, b });
                    edgeFaces.Add(new List<int>(2));
                    edgeFine.Add(-1);
                    vertEdges[a].Add(ei); vertEdges[b].Add(ei);
                }
                edgeFaces[ei].Add(f);
                if (e >= 0) edgeFine[ei] = edgeFine[ei] == -1 || edgeFine[ei] == e ? e : -2;
            }
        }
        for (int ei = 0; ei < ends.Count; ei++)
        {
            var fl = edgeFaces[ei];
            if (fl.Count > 2) return false;
            if (edgeFine[ei] < 0 || !AllGood(fl, lv.GoodFaces)) continue;
            rows.Begin(edgeFine[ei]);
            if (fl.Count == 1) { rows.Add(ends[ei][0], 0.5); rows.Add(ends[ei][1], 0.5); }
            else
            {
                rows.Add(ends[ei][0], 0.25); rows.Add(ends[ei][1], 0.25);
                foreach (int f in fl) AddFacePoint(rows, c, f, 0.25);
            }
            rows.End();
        }
        for (int v = 0; v < c.NV; v++)
        {
            if (!AllGood(vertFaces[v], lv.GoodFaces)) continue;
            rows.Begin(lv.FineOfCoarse[v]);
            var borderEnds = new List<int>();
            foreach (int ei in vertEdges[v])
                if (edgeFaces[ei].Count == 1) borderEnds.Add(Other(ends[ei], v));
            int n = vertEdges[v].Count;
            if (borderEnds.Count == 2 && vertFaces[v].Count > 1)
            {
                rows.Add(v, 0.75); rows.Add(borderEnds[0], 0.125); rows.Add(borderEnds[1], 0.125);
            }
            else if (borderEnds.Count > 0 || n < 3) rows.Add(v, 1.0);
            else
            {
                // (Q + 2R + (n - 3) v) / n
                foreach (int f in vertFaces[v]) AddFacePoint(rows, c, f, 1.0 / (vertFaces[v].Count * n));
                foreach (int ei in vertEdges[v])
                {
                    rows.Add(v, 1.0 / (n * n));
                    rows.Add(Other(ends[ei], v), 1.0 / (n * n));
                }
                rows.Add(v, (n - 3.0) / n);
            }
            rows.End();
        }
        ToSparse(lv, rows, c.NV);
        return true;
    }

    static bool AllGood(List<int> faces, int goodFaces)
    {
        foreach (int f in faces) if (f >= goodFaces) return false;
        return true;
    }

    static int Other(int[] ends, int v) { return ends[0] == v ? ends[1] : ends[0]; }

    // the operator's rows while it is built: one row open at a time, written to one shared pool; a row begun again replaces
    // the earlier one
    class Rows
    {
        public readonly int[] Off, Len;   // per fine vertex: its row in the pool (Len -1: no rule)
        public readonly List<int> Col = new List<int>();
        public readonly List<double> W = new List<double>();
        int open;

        public Rows(int count)
        {
            Off = new int[count]; Len = new int[count];
            for (int r = 0; r < count; r++) Len[r] = -1;
        }

        public void Begin(int r) { open = r; Off[r] = Col.Count; }

        public void End() { Len[open] = Col.Count - Off[open]; }

        // adds w to column v of the open row (a short scan: rows hold 2-20 columns)
        public void Add(int v, double w)
        {
            for (int j = Off[open]; j < Col.Count; j++)
                if (Col[j] == v) { W[j] += w; return; }
            Col.Add(v); W.Add(w);
        }
    }

    static void AddFacePoint(Rows rows, Mesh c, int f, double w)
    {
        int s = c.Start[f], n = c.Start[f + 1] - s;
        for (int k = 0; k < n; k++) rows.Add(c.Corner[s + k], w / n);
    }

    // rows with no rule (null) stay empty: they give 0 and HasRow is false
    static void ToSparse(Level lv, Rows rows, int coarseCount)
    {
        int count = rows.Len.Length, nnz = 0;
        foreach (int len in rows.Len) if (len > 0) nnz += len;
        lv.HasRow = new bool[count];
        lv.RowStart = new int[count + 1]; lv.Col = new int[nnz]; lv.W = new double[nnz];
        var colCount = new int[coarseCount + 1];
        int i = 0;
        for (int r = 0; r < count; r++)
        {
            if (rows.Len[r] >= 0)
            {
                lv.HasRow[r] = true;
                for (int j = rows.Off[r], end = j + rows.Len[r]; j < end; j++)
                {
                    int col = rows.Col[j];
                    lv.Col[i] = col; lv.W[i] = rows.W[j]; colCount[col + 1]++; i++;
                }
            }
            lv.RowStart[r + 1] = i;
        }
        for (int k = 0; k < coarseCount; k++) colCount[k + 1] += colCount[k];
        lv.TStart = (int[])colCount.Clone(); lv.TCol = new int[nnz]; lv.TW = new double[nnz];
        var fill = (int[])colCount.Clone();
        for (int r = 0; r < count; r++)
            for (int j = lv.RowStart[r]; j < lv.RowStart[r + 1]; j++)
            {
                int at = fill[lv.Col[j]]++;
                lv.TCol[at] = r; lv.TW[at] = lv.W[j];
            }
    }

    // fit

    // one output buffer per level for Apply (transposed: false) or ApplyT (true), reused across calls
    static double[][] Buffers(int n, bool transposed)
    {
        var b = new double[n][];
        for (int k = 0; k < n; k++) b[k] = new double[((transposed ? levels[k].TStart : levels[k].RowStart).Length - 1) * 3];
        return b;
    }

    // TurboSmooth n times on coarse positions x (xyz flat), level by level; the result is buf[0], overwritten by the next call
    static double[] Apply(double[] x, int n, double[][] buf)
    {
        for (int k = n - 1; k >= 0; k--) x = Mul(levels[k].RowStart, levels[k].Col, levels[k].W, x, buf[k]);
        return x;
    }

    // the result is buf[n - 1], overwritten by the next call
    static double[] ApplyT(double[] y, int n, double[][] buf)
    {
        for (int k = 0; k < n; k++) y = Mul(levels[k].TStart, levels[k].TCol, levels[k].TW, y, buf[k]);
        return y;
    }

    static double[] Mul(int[] start, int[] col, double[] w, double[] x, double[] y)
    {
        int rows = start.Length - 1;
        for (int r = 0; r < rows; r++)
        {
            double a = 0, b = 0, c = 0;
            for (int j = start[r]; j < start[r + 1]; j++)
            {
                int i = col[j] * 3;
                a += w[j] * x[i]; b += w[j] * x[i + 1]; c += w[j] * x[i + 2];
            }
            y[r * 3] = a; y[r * 3 + 1] = b; y[r * 3 + 2] = c;
        }
        return y;
    }

    static double Dot(double[] a, double[] b)
    {
        double s = 0;
        for (int i = 0; i < a.Length; i++) s += a[i] * b[i];
        return s;
    }

    // the fine values outside mask set to 0
    static void Mask(double[] y, bool[] mask)
    {
        for (int i = 0; i < y.Length; i++) if (!mask[i / 3]) y[i] = 0;
    }

    // least squares |S^n x - source| over the vertices in mask, conjugate gradients on the normal equations, from x as given
    static void Fit(double[] x, int n, bool[] mask, double[][] fwd)
    {
        var bwd = Buffers(n, true);
        var fx = Apply(x, n, fwd);
        var r = new double[fx.Length];
        for (int i = 0; i < r.Length; i++) r[i] = source[i] - fx[i];
        Mask(r, mask);
        var z = ApplyT(r, n, bwd);
        var p = (double[])z.Clone();
        double zz = Dot(z, z), stop = zz * 1e-24;
        for (int it = 0; it < MaxIterations && zz > stop && zz > 0; it++)
        {
            var w = Apply(p, n, fwd);
            Mask(w, mask);
            double ww = Dot(w, w);
            if (ww == 0) break;
            double alpha = zz / ww;
            for (int i = 0; i < x.Length; i++) x[i] += alpha * p[i];
            for (int i = 0; i < r.Length; i++) r[i] -= alpha * w[i];
            z = ApplyT(r, n, bwd);
            double zzNew = Dot(z, z);
            double beta = zzNew / zz;
            for (int i = 0; i < p.Length; i++) p[i] = z[i] + beta * p[i];
            zz = zzNew;
        }
    }

    // per corner of the n-level cage: the original corner it came from, through every level
    static int[] Sources(int n)
    {
        var src = (int[])levels[n - 1].Coarse.Src.Clone();
        for (int k = n - 2; k >= 0; k--)
            for (int i = 0; i < src.Length; i++) src[i] = levels[k].Coarse.Src[src[i]];
        return src;
    }

    // out: each coarse face as a fan (c0, ci, ci+1); only its outline edges are visible, so Max makes it one polygon again;
    // src: per coarse corner, the original corner its map values come from
    static void Triangulate(Mesh c, int[] src)
    {
        int tris = 0;
        for (int f = 0; f < c.NF; f++) tris += c.Start[f + 1] - c.Start[f] - 2;
        OutTris = new int[tris * 3]; OutTriSrc = new int[tris * 3]; OutEdgeVis = new int[tris * 3]; OutTriMat = new int[tris]; OutTriSg = new int[tris];
        int t = 0;
        for (int f = 0; f < c.NF; f++)
        {
            int s = c.Start[f], n = c.Start[f + 1] - s;
            for (int i = 1; i < n - 1; i++, t++)
            {
                OutTris[t * 3] = c.Corner[s] + 1; OutTris[t * 3 + 1] = c.Corner[s + i] + 1; OutTris[t * 3 + 2] = c.Corner[s + i + 1] + 1;
                OutTriSrc[t * 3] = src[s] + 1; OutTriSrc[t * 3 + 1] = src[s + i] + 1; OutTriSrc[t * 3 + 2] = src[s + i + 1] + 1;
                OutEdgeVis[t * 3] = i == 1 ? 1 : 0;
                OutEdgeVis[t * 3 + 1] = 1;
                OutEdgeVis[t * 3 + 2] = i == n - 2 ? 1 : 0;
                OutTriMat[t] = c.Mat[f]; OutTriSg[t] = c.Sg[f];
            }
        }
    }
}
