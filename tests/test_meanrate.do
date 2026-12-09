* tests for meanrate.ado (a fixture for test_tripcheck.do)
clear
input y n
1 4
2 4
. 4
3 2
end
meanrate, success(y) denominator(n)
assert r(N) == 3
assert abs(r(rate) - 6/10) < 1e-9
meanrate, success(y) denominator(n) minn(3)
assert abs(r(rate) - 3/8) < 1e-9
rcof "meanrate, success(y) denominator(n) minn(0)" == 198
