* ==============================================================================
* test_tripcheck.do: test battery for the tripcheck package
* Run from any scratch directory:
*   stata-mp -b do "<package folder>/test_tripcheck.do" "<package folder>"
* Judge by the log: it ends with "ALL TRIPCHECK TESTS PASSED", and it has no
* failed assertion. Stata names the batch log after the last argument. Each
* tripcheck call starts new batch runs of Stata; the battery takes under a
* minute.
* ==============================================================================

* --- paths: set once here; nothing below is hard-coded -----------------------
* pkgroot: argument 1 if given, else an existing $pkgroot, else the current
* folder when it holds tripcheck.ado (a repo clone), else the folder of the
* tripcheck.ado that findfile locates on the adopath.
if `"`1'"' != "" global pkgroot `"`1'"'
if `"$pkgroot"' == "" {
    capture confirm file `"`c(pwd)'/tripcheck.ado"'
    if !_rc global pkgroot `"`c(pwd)'"'
    else {
        findfile tripcheck.ado
        local _fn `"`r(fn)'"'
        global pkgroot = substr(`"`_fn'"', 1, strlen(`"`_fn'"') - strlen("/tripcheck.ado"))
    }
}

version 16.0
clear all
set more off
set varabbrev off
adopath ++ "$pkgroot"
which tripcheck

* a scratch folder for the files the tests write
tempfile tf
global tcw "`tf'_tests"
mkdir "$tcw"
global fx "$pkgroot/tests"
copy "$fx/meanrate.ado"        "$tcw/meanrate.ado"
copy "$fx/test_meanrate.do"    "$tcw/test_meanrate.do"
copy "$fx/meanrate_faults.txt" "$tcw/meanrate_faults.txt"
cd "$tcw"

* ==============================================================================
* Test 1: list numbers the faults without running anything
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 1: list"
tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(meanrate_faults.txt) list
assert r(N) == 3
assert r(caught) == .
tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(meanrate_faults.txt) auto list
assert r(N) == 11

* ==============================================================================
* Test 2: an ado-file, faults from a file plus auto
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 2: code mode on an ado-file"
tripcheck code using meanrate.ado, tests(test_meanrate.do) ///
    faults(meanrate_faults.txt) auto saving(res2, replace)
assert r(N) == 11
assert r(caught) == 9
assert r(missed) == 2
assert r(noresult) == 0
assert "`r(missedlist)'" == "1 7"
assert "`r(stata)'" != ""
local tests `"`r(tests)'"'
mata: st_local("b", pathbasename(st_local("tests")))
assert "`b'" == "test_meanrate.do"
preserve
use res2, clear
assert _N == 11
assert fault == _n
confirm variable description line was now result rc message seconds
assert result == "missed" if inlist(fault, 1, 7)
assert result == "caught" if !inlist(fault, 1, 7)
assert rc == 9 if fault == 2
assert message == "assertion is false" if fault == 2
assert line == 12 if fault == 7
* an auto fault keeps the whole line, before and after (char(96) is the
* left quote, written this way so the do-file does not expand it)
assert strpos(was[7], "if " + char(96) + "denominator' < " + char(96) + "minn'") > 0
assert strpos(now[7], "if " + char(96) + "denominator' <= " + char(96) + "minn'") > 0
* a fault from the file keeps its change and to text
assert was[2] == "markout " + char(96) + "touse' " + char(96) + "success' " + char(96) + "denominator'"
assert now[2] == "markout " + char(96) + "touse'"
assert description[5] == "line 7 removed (exit)"
restore

* the original file is untouched
tempname h
file open `h' using meanrate.ado, read text
local changed 0
file read `h' line
while r(eof) == 0 {
    if strpos(`"`macval(line)'"', "exit 9999") local changed 1
    file read `h' line
}
file close `h'
assert `changed' == 0
checksum meanrate.ado
local ck1 = r(checksum)
checksum "$fx/meanrate.ado"
assert r(checksum) == `ck1'

* ==============================================================================
* Test 3: only() runs a subset and keeps the numbering
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 3: only()"
tripcheck code using meanrate.ado, tests(test_meanrate.do) ///
    faults(meanrate_faults.txt) auto only(7 2) saving(res3, replace)
assert r(N) == 2
assert r(caught) == 1
assert "`r(missedlist)'" == "7"
preserve
use res3, clear
assert fault[1] == 7 & fault[2] == 2
restore
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) ///
    faults(meanrate_faults.txt) only(4)
assert _rc == 198

* ==============================================================================
* Test 4: a do-file with its own tripwires, and the example faults file
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 4: code mode on a do-file"
copy "$pkgroot/tripcheck_step.do"   tripcheck_step.do, replace
copy "$pkgroot/tripcheck_faults.txt" tripcheck_faults.txt, replace
tripcheck code using tripcheck_step.do, faults(tripcheck_faults.txt) auto
assert r(N) == 5
assert r(caught) == 4
assert "`r(missedlist)'" == "4"
* the auto faults leave the check lines alone
tripcheck code using tripcheck_step.do, auto list
assert r(N) == 2

* ==============================================================================
* Test 5: data mode, defects written by tripcheck (auto)
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 5: data mode, auto"
copy "$pkgroot/tripcheck_checks.do"  tripcheck_checks.do, replace
copy "$pkgroot/tripcheck_defects.txt" tripcheck_defects.txt, replace
sysuse nlsw88, clear
datasignature
local sig `"`r(datasignature)'"'
local fname `"`c(filename)'"'
tripcheck data using tripcheck_checks.do, auto vars(wage) saving(res5, replace)
assert r(N) == 8
assert r(caught) == 6
assert r(missed) == 2
assert r(notplanted) == 0
assert "`r(missedlist)'" == "4 5"
* the data in memory are unchanged
datasignature
assert `"`r(datasignature)'"' == `"`sig'"'
assert `"`c(filename)'"' == `"`fname'"'
preserve
use res5, clear
assert description[4] == "wage: a missing value"
assert code[4] == "replace wage = . in 1"
assert code[5] == "replace wage = 42000 in 1"
assert rc[1] == 459 & rc[7] == 109 & rc[8] == 111
restore

* vars() needs auto; list works without running
capture noisily tripcheck data using tripcheck_checks.do, faults(tripcheck_defects.txt) vars(wage)
assert _rc == 198
tripcheck data using tripcheck_checks.do, auto list
* nlsw88: 3 record-level defects; 17 variables, 1 string (make has none here)
assert r(N) > 50

* ==============================================================================
* Test 6: data mode from a file, defects from a file, one that cannot be planted
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 6: data mode, data() and a faults file"
sysuse nlsw88, clear
save nlsw_copy, replace
sysuse auto, clear
file open `h' using bad_defects.txt, write replace text
file write `h' "fault  a wage recorded in cents" _n
file write `h' "run    replace wage = wage * 100 in 1" _n
file write `h' "fault  a typo in the planting code" _n
file write `h' "run    replace wagee = 1 in 1" _n
file write `h' "fault  two lines of code" _n
file write `h' "run    replace married = 2 in 1" _n
file write `h' "run    replace married = 3 in 2" _n
file close `h'
tripcheck data using tripcheck_checks.do, data(nlsw_copy.dta) ///
    faults(bad_defects.txt) saving(res6, replace)
assert r(N) == 3
assert r(caught) == 1
assert r(missed) == 1
assert r(notplanted) == 1
assert "`r(missedlist)'" == "1"
* the auto data in memory stay in memory
assert c(N) == 74
preserve
use res6, clear
assert result[2] == "not planted" & rc[2] == 111
assert code[3] == "replace married = 2 in 1" + char(10) + "replace married = 3 in 2"
restore
tripcheck data using tripcheck_checks.do, data(nlsw_copy.dta) faults(tripcheck_defects.txt)
assert r(caught) == 2
assert "`r(missedlist)'" == "1"

* ==============================================================================
* Test 7: errors in the faults file and in the call
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 7: errors"
* change text that occurs twice
file open `h' using f_twice.txt, write replace text
file write `h' "fault  ambiguous" _n "change quietly summarize" _n "to     summarize" _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(f_twice.txt)
assert _rc == 198
* change text that does not occur
file open `h' using f_none.txt, write replace text
file write `h' "fault  absent" _n "change no such text" _n "to     other text" _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(f_none.txt)
assert _rc == 198
* a change line with no to line
file open `h' using f_noto.txt, write replace text
file write `h' "fault  half" _n "change markout" _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(f_noto.txt)
assert _rc == 198
* an unknown keyword
file open `h' using f_kw.txt, write replace text
file write `h' "fault  x" _n "swap   a" _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(f_kw.txt)
assert _rc == 198
* run lines are for data mode only
file open `h' using f_run.txt, write replace text
file write `h' "fault  x" _n "run    drop in 1" _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(f_run.txt)
assert _rc == 198
* no faults() and no auto; an ado-file without tests(); a missing file
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do)
assert _rc == 198
capture noisily tripcheck code using meanrate.ado, auto
assert _rc == 198
capture noisily tripcheck code using nosuchfile.ado, tests(test_meanrate.do) auto
assert _rc == 601
capture noisily tripcheck code using meanrate_faults.txt, auto
assert _rc == 198
capture noisily tripcheck banana
assert _rc == 198
* saving() to an existing file without replace
capture noisily tripcheck code using meanrate.ado, tests(test_meanrate.do) auto saving(res2)
assert _rc == 602
* no data in memory and no data()
clear
capture noisily tripcheck data using tripcheck_checks.do, auto
assert _rc == 198

* ==============================================================================
* Test 8: checks that fail on clean code, and checks that never use the copy
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 8: clean-run and control-run errors"
file open `h' using test_wrong.do, write replace text
file write `h' "sysuse auto, clear" _n "meanrate, success(rep78) denominator(mpg)" _n "assert r(N) == 1" _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(test_wrong.do) auto
assert _rc == 9
* tests that load the command from another folder by path
mkdir sub
file open `h' using sub/test_bypath.do, write replace text
file write `h' `"capture program drop meanrate"' _n
file write `h' `"run "$fx/meanrate.ado""' _n
file write `h' `"do "$fx/test_meanrate.do""' _n
file close `h'
capture noisily tripcheck code using meanrate.ado, tests(sub/test_bypath.do) auto
assert _rc == 9
* data checks that load data of their own
file open `h' using checks_owndata.do, write replace text
file write `h' "sysuse nlsw88, clear" _n "isid idcode" _n
file close `h'
sysuse nlsw88, clear
capture noisily tripcheck data using checks_owndata.do, auto vars(wage)
assert _rc == 9

* ==============================================================================
* Test 9: the time limit stops a fault that loops forever (not on Windows)
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 9: timelimit()"
if c(os) != "Windows" {
    copy "$fx/loop.do" loop.do, replace
    tripcheck code using loop.do, auto timelimit(5) saving(res9, replace)
    assert r(N) == 2
    assert r(caught) == 1
    assert r(noresult) == 1
    preserve
    use res9, clear
    assert result[2] == "no result"
    assert message[2] == "stopped at the time limit (5 seconds)"
    restore
}

* ==============================================================================
* Test 10: keep leaves the work folder with one log per run
* ==============================================================================
display as text "{hline 70}"
display as text "TEST 10: keep"
tripcheck code using meanrate.ado, tests(test_meanrate.do) faults(meanrate_faults.txt) keep
local work `"`r(work)'"'
confirm file `"`work'/logs/clean.log"'
confirm file `"`work'/logs/control.log"'
confirm file `"`work'/logs/fault_001.log"'
confirm file `"`work'/logs/fault_003.log"'
if c(os) == "Windows" {
    local w = subinstr(`"`work'"', "/", "\", .)
    shell rmdir /s /q "`w'"
}
else shell rm -rf "`work'"

* clean up: the scratch folder, and the work folders that Test 8 kept on
* purpose (tripcheck keeps them after a failed clean or control run). They
* share this session's temporary-file prefix.
cd "`c(tmpdir)'"
tempfile pfx
mata: st_local("pfx", pathbasename(st_local("pfx")))
local pfx = substr("`pfx'", 1, strpos("`pfx'", ".") - 1)
local kept : dir "`c(tmpdir)'" dirs "`pfx'*_tripcheck*"
foreach d of local kept {
    if c(os) == "Windows" shell rmdir /s /q "`c(tmpdir)'`d'"
    else shell rm -rf "`c(tmpdir)'/`d'"
}
local kept : dir "`c(tmpdir)'" dirs "`pfx'*_tripcheck*"
assert `"`kept'"' == ""
if c(os) == "Windows" {
    local w = subinstr("$tcw", "/", "\", .)
    shell rmdir /s /q "`w'"
}
else shell rm -rf "$tcw"

display as result "ALL TRIPCHECK TESTS PASSED"
