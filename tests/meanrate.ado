*! meanrate: a small command that tripcheck test_tripcheck.do plants faults in
program define meanrate, rclass
    version 16.0
    syntax , Success(varname numeric) Denominator(varname numeric) [MINn(integer 1)]
    if `minn' < 1 {
        display as error "minn() must be at least 1"
        exit 198
    }
    tempvar touse
    mark `touse'
    markout `touse' `success' `denominator'
    quietly replace `touse' = 0 if `denominator' < `minn'
    quietly summarize `success' if `touse', meanonly
    local s = r(sum)
    quietly summarize `denominator' if `touse', meanonly
    local d = r(sum)
    return scalar rate = `s' / `d'
    return scalar N = r(N)
end
