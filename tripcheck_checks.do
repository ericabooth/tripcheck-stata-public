* tripcheck_checks.do: what must be true of the nlsw88 extract
isid idcode
assert _N == 2246
assert wage > 0
assert inlist(married, 0, 1)
