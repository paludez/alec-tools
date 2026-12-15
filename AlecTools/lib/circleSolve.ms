-- Circles found from points and lines (the base modes of the round create types, lib/shapes.ms). Pure math, no scene.
-- In 3D a circle is #(center, radius, normal), the normal a unit vector. The tangent circles work in a plane's XY (z ignored):
-- a line is #(n, d), n its unit normal in XY, n . p + d the signed distance of p; a circle there is #(center, radius).
-- Each gives undefined when there is none.

-- the circle through p1, p2, p3; undefined when they are on one line
fn AlecTools_circle3P p1 p2 p3 =
(
	local a = p1 - p3
	local b = p2 - p3
	local n = cross a b
	local nn = dot n n
	if nn <= 1e-12 * (dot a a) * (dot b b) then undefined
	else
	(
		local c = p3 + (cross ((dot a a) * b - (dot b b) * a) n) / (2 * nn)
		#(c, distance c p1, normalize n)
	)
)

-- the normal of the plane nearest to pts around their middle c: the pairs' cross products, each turned to agree with the sum
fn AlecTools_pointsNormal pts c =
(
	local n = [0, 0, 0]
	for i = 1 to pts.count do
	(
		local k = cross (pts[i] - c) (pts[(mod i pts.count) + 1] - c)
		n += if dot k n < 0 then -k else k
	)
	n
)

-- the circle nearest to pts (3 or more; least squares in their plane, exact through 3); undefined when they are on one line
fn AlecTools_circleFit pts =
(
	local c0 = [0, 0, 0]
	for p in pts do c0 += p
	c0 /= pts.count
	local n = AlecTools_pointsNormal pts c0
	local far = pts[1]
	for p in pts where distance p c0 > distance far c0 do far = p
	if length n <= 1e-9 * (distance far c0) ^ 2 then undefined
	else
	(
		n = normalize n
		local u = normalize ((far - c0) - n * (dot (far - c0) n))
		local v = cross n u
		local sxx = 0.0; local sxy = 0.0; local syy = 0.0; local sxz = 0.0; local syz = 0.0; local sz = 0.0
		for p in pts do
		(
			local x = dot (p - c0) u
			local y = dot (p - c0) v
			local z = x * x + y * y
			sxx += x * x; sxy += x * y; syy += y * y; sxz += x * z; syz += y * z; sz += z
		)
		local det = sxx * syy - sxy * sxy
		if det <= 1e-12 * sxx * syy then undefined
		else
		(
			-- x^2 + y^2 + D x + E y + F = 0; the middle is the points' centroid, so F = -sz / count
			local d = (-sxz * syy + syz * sxy) / det
			local e = (-syz * sxx + sxz * sxy) / det
			local f = -sz / pts.count
			#(c0 + u * (-d / 2) + v * (-e / 2), sqrt (d * d / 4 + e * e / 4 - f), n)
		)
	)
)

-- the line through a and b in XY
fn AlecTools_lineEq a b =
(
	local u = [b.x - a.x, b.y - a.y, 0]
	if length u < 1e-6 then undefined
	else
	(
		u = normalize u
		local n = [-u.y, u.x, 0]
		#(n, -(n.x * a.x + n.y * a.y))
	)
)

fn AlecTools_lineSide l p = if l[1].x * p.x + l[1].y * p.y + l[2] < 0 then -1 else 1

-- tangent to lines l1 and l2, on the side of each that m is on. Radius r: of the 2 lines' corner there (between parallel lines
-- the radius is half their gap and m slides the center). No r: the center is m moved onto the corner's bisector
fn AlecTools_circleTanTwo l1 l2 m r =
(
	local s1 = AlecTools_lineSide l1 m
	local s2 = AlecTools_lineSide l2 m
	local n1 = l1[1]
	local n2 = l2[1]
	local det = n1.x * n2.y - n1.y * n2.x
	if r != undefined and abs det > 1e-9 then
	(
		local e1 = s1 * r - l1[2]
		local e2 = s2 * r - l2[2]
		#([(e1 * n2.y - e2 * n1.y) / det, (n1.x * e2 - n2.x * e1) / det, 0], r)
	)
	else
	(
		-- the bisector a . c + b = 0, where both signed distances are the same radius
		local a = s2 * n1 - s1 * n2
		local b = s2 * l1[2] - s1 * l2[2]
		local m0 = [m.x, m.y, 0]
		if dot a a < 1e-12 then undefined
		else
		(
			local c = m0 - a * (((dot a m0) + b) / (dot a a))
			local rr = s1 * ((dot n1 c) + l1[2])
			if rr < 1e-6 then undefined else #(c, rr)
		)
	)
)

-- the determinant of the 3 x 3 matrix of rows a, b, c
fn AlecTools_det3 a b c = dot a (cross b c)

-- tangent to lines l1, l2, l3: of the circles there (inscribed and escribed) the smallest that holds m, else the one whose
-- center is nearest to m
fn AlecTools_circleTanThree l1 l2 l3 m =
(
	local found = #()
	local d = [-l1[2], -l2[2], -l3[2]]
	for s2 in #(1, -1) do for s3 in #(1, -1) do
	(
		-- unknowns cx, cy, r: n_i . c - s_i r = -d_i
		local r1 = [l1[1].x, l1[1].y, -1]
		local r2 = [l2[1].x, l2[1].y, -s2]
		local r3 = [l3[1].x, l3[1].y, -s3]
		local det = AlecTools_det3 r1 r2 r3
		if abs det > 1e-9 do
		(
			-- Cramer, column by column
			local c1 = [d.x, r1.y, r1.z]
			local c2 = [d.y, r2.y, r2.z]
			local c3 = [d.z, r3.y, r3.z]
			local x = (AlecTools_det3 c1 c2 c3) / det
			local y = (AlecTools_det3 [r1.x, d.x, r1.z] [r2.x, d.y, r2.z] [r3.x, d.z, r3.z]) / det
			local r = abs ((AlecTools_det3 [r1.x, r1.y, d.x] [r2.x, r2.y, d.y] [r3.x, r3.y, d.z]) / det)
			if r > 1e-6 do append found #([x, y, 0], r)
		)
	)
	local m0 = [m.x, m.y, 0]
	local best = undefined
	for c in found where distance c[1] m0 <= c[2] and (best == undefined or c[2] < best[2]) do best = c
	if best == undefined do
		for c in found where best == undefined or distance c[1] m0 < distance best[1] m0 do best = c
	best
)
