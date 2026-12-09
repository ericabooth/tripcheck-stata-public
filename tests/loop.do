* a do-file whose own check runs after a loop (a fixture for test_tripcheck.do)
local i = 1
while `i' <= 3 {
    local i = `i' + 1
}
assert `i' == 4
