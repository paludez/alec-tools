-- Shared test helpers, loaded by AlecTest_run before each test.
global T_fails = #()  -- labels of the failed checks
global T_check = fn check label ok = (format "% %\n" (if ok then "PASS" else "FAIL") label; if not ok do append T_fails label; ok)  -- one check
global T_near = fn near a b tol:0.01 = (if isKindOf a Point3 then distance a b else abs (a - b)) < tol  -- numbers or points within tol
global T_end = fn finish = (format "% failed\n" T_fails.count; for f in T_fails do format "FAIL %\n" f; T_fails = #())  -- last lines of a test
