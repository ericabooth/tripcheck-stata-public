*! version 0.1.1  2026-12-09  Eric A. Booth, Sr Researcher, Texas 2036
*! tripcheck: plant one fault at a time and see whether your checks catch it
* version 16.0 suffices: Mata, shell, and long-standing syntax only.

program define tripcheck
    version 16.0
    gettoken sub rest : 0, parse(" ,")
    if `"`sub'"' == "code" {
        _tripcheck_code `macval(rest)'
    }
    else if `"`sub'"' == "data" {
        _tripcheck_data `macval(rest)'
    }
    else {
        display as error "type {bf:tripcheck code} or {bf:tripcheck data}; see {help tripcheck}"
        exit 198
    }
end

* ---------------------------------------------------------------------------
* tripcheck code: faults planted in a do-file or an ado-file
* ---------------------------------------------------------------------------
program define _tripcheck_code, rclass
    version 16.0
    syntax using/ , [TESTs(string) FAULTs(string) AUTO ONLY(numlist integer >0) LIST ///
        SAVing(string asis) STATA(string) TIMElimit(integer 0) KEEP]

    _tripcheck_path `"`using'"' "file to plant faults in"
    local target `"`r(path)'"'
    mata: st_local("ext", strlower(pathsuffix(st_local("target"))))
    if !inlist("`ext'", ".ado", ".do") {
        display as error "tripcheck code plants faults in a .do or an .ado file"
        exit 198
    }
    local isado = "`ext'" == ".ado"
    if `isado' & `"`tests'"' == "" {
        display as error "an ado-file needs tests(): the do-file that runs its tests"
        exit 198
    }
    if `"`faults'"' == "" & "`auto'" == "" {
        display as error "give faults() (a file of faults to plant), auto, or both"
        exit 198
    }
    if `"`tests'"' != "" {
        _tripcheck_path `"`tests'"' "tests file"
        local tests `"`r(path)'"'
    }
    if `"`faults'"' != "" {
        _tripcheck_path `"`faults'"' "faults file"
        local faults `"`r(path)'"'
    }
    if `timelimit' < 0 {
        display as error "timelimit() must be 0 (automatic) or a number of seconds"
        exit 198
    }
    if `"`saving'"' != "" _tripcheck_saving `saving'

    mata: pathsplit(st_local("target"), _tc_d = "", _tc_n = ""); st_local("tdir", _tc_d); st_local("tname", _tc_n)
    if "`list'" == "" {
        _tripcheck_exe `"`stata'"'
        local exe `"`r(exe)'"'
        _tripcheck_work
        local work `"`r(work)'"'
        local copydir `"`work'/copy"'
        mkdir `"`copydir'"'
        * an ado-file's tests run in a copy of its folder, so files the tests
        * read beside the command are there
        if `isado' {
            local files : dir `"`tdir'"' files "*"
            local nf : word count `files'
            if `nf' > 500 {
                display as error "the folder holding `tname' has more than 500 files;"
                display as error "copy the command and its tests to a folder of their own"
                capture _tripcheck_cleanup `"`work'"'
                exit 198
            }
            foreach f of local files {
                quietly copy `"`tdir'/`f'"' `"`copydir'/`f'"', replace
            }
        }
    }
    local cwd `"`c(pwd)'"'
    local win = c(os) == "Windows"
    local perl ""
    if !`win' {
        foreach p in /usr/bin/perl /bin/perl /usr/local/bin/perl /opt/homebrew/bin/perl {
            if "`perl'" == "" {
                capture confirm file "`p'"
                if !_rc local perl "`p'"
            }
        }
    }
    local _tc_keepwork 0
    local _tc_ran 0
    capture noisily mata: _tc_main(0)
    local rc = _rc
    if "`list'" == "" {
        if (`rc' & `_tc_ran') | "`keep'" != "" | `_tc_keepwork' {
            display as text `"  The runs are in {browse `"`work'"'}"'
        }
        else capture _tripcheck_cleanup `"`work'"'
    }
    if `rc' {
        capture mata: mata drop __tripcheck_R
        exit `rc'
    }
    if "`list'" == "" & `"`saving'"' != "" {
        preserve
        mata: _tc_tostata(0)
        save `saving'
        restore
    }
    capture mata: mata drop __tripcheck_R
    return scalar N = `tc_N'
    if "`list'" == "" {
        return scalar caught = `tc_caught'
        return scalar missed = `tc_missed'
        return scalar noresult = `tc_noresult'
        return local missedlist "`tc_missedlist'"
        return local stata `"`exe'"'
        if "`keep'" != "" return local work `"`work'"'
    }
    if `"`tests'"' != "" return local tests `"`tests'"'
    return local file `"`target'"'
end

* ---------------------------------------------------------------------------
* tripcheck data: defects planted in a dataset, checked by a do-file
* ---------------------------------------------------------------------------
program define _tripcheck_data, rclass
    version 16.0
    syntax using/ , [DATA(string) FAULTs(string) AUTO VARs(string) ONLY(numlist integer >0) ///
        LIST SAVing(string asis) STATA(string) TIMElimit(integer 0) KEEP]

    _tripcheck_path `"`using'"' "checks file"
    local checks `"`r(path)'"'
    if `"`faults'"' == "" & "`auto'" == "" {
        display as error "give faults() (a file of defects to plant), auto, or both"
        exit 198
    }
    if `"`faults'"' != "" {
        _tripcheck_path `"`faults'"' "faults file"
        local faults `"`r(path)'"'
    }
    if `"`vars'"' != "" & "`auto'" == "" {
        display as error "vars() picks the variables for auto; add auto"
        exit 198
    }
    if `"`data'"' != "" {
        _tripcheck_path `"`data'"' "data file"
        local data `"`r(path)'"'
    }
    else if c(k) == 0 {
        display as error "no data in memory; load the data or give data()"
        exit 198
    }
    if `timelimit' < 0 {
        display as error "timelimit() must be 0 (automatic) or a number of seconds"
        exit 198
    }
    if `"`saving'"' != "" _tripcheck_saving `saving'

    * the variables for auto, checked against the data
    if "`auto'" != "" {
        if `"`data'"' != "" {
            preserve
            quietly use `"`data'"', clear
        }
        if `"`vars'"' == "" unab vars : _all
        else unab vars : `vars'
        mata: __tripcheck_A = _tc_autodata(tokens(st_local("vars")))
        if `"`data'"' != "" restore
    }

    if "`list'" == "" {
        _tripcheck_exe `"`stata'"'
        local exe `"`r(exe)'"'
        _tripcheck_work
        local work `"`r(work)'"'
        if `"`data'"' != "" {
            preserve
            quietly use `"`data'"', clear
            quietly save `"`work'/clean.dta"'
            restore
        }
        else {
            preserve
            quietly save `"`work'/clean.dta"'
            restore
        }
    }
    local cwd `"`c(pwd)'"'
    local win = c(os) == "Windows"
    local perl ""
    if !`win' {
        foreach p in /usr/bin/perl /bin/perl /usr/local/bin/perl /opt/homebrew/bin/perl {
            if "`perl'" == "" {
                capture confirm file "`p'"
                if !_rc local perl "`p'"
            }
        }
    }
    local _tc_keepwork 0
    local _tc_ran 0
    capture noisily mata: _tc_main(1)
    local rc = _rc
    capture mata: mata drop __tripcheck_A
    if "`list'" == "" {
        if (`rc' & `_tc_ran') | "`keep'" != "" | `_tc_keepwork' {
            display as text `"  The runs are in {browse `"`work'"'}"'
        }
        else capture _tripcheck_cleanup `"`work'"'
    }
    if `rc' {
        capture mata: mata drop __tripcheck_R
        exit `rc'
    }
    if "`list'" == "" & `"`saving'"' != "" {
        preserve
        mata: _tc_tostata(1)
        save `saving'
        restore
    }
    capture mata: mata drop __tripcheck_R
    return scalar N = `tc_N'
    if "`list'" == "" {
        return scalar caught = `tc_caught'
        return scalar missed = `tc_missed'
        return scalar notplanted = `tc_notplanted'
        return scalar noresult = `tc_noresult'
        return local missedlist "`tc_missedlist'"
        return local stata `"`exe'"'
        if "`keep'" != "" return local work `"`work'"'
    }
    if `"`data'"' != "" return local data `"`data'"'
    return local checks `"`checks'"'
end

* ---------------------------------------------------------------------------
* helpers
* ---------------------------------------------------------------------------
program define _tripcheck_path, rclass
    args p what
    mata: st_local("p", pathisabs(st_local("p")) ? st_local("p") : pathjoin(c("pwd"), st_local("p")))
    capture confirm file `"`p'"'
    if _rc {
        display as error `"`what' not found: `p'"'
        exit 601
    }
    return local path `"`p'"'
end

program define _tripcheck_saving
    syntax anything(name=fn) [, replace]
    if "`replace'" == "" {
        local f `fn'
        mata: st_local("sfx", pathsuffix(st_local("f")))
        if "`sfx'" == "" local f "`f'.dta"
        capture confirm new file `"`f'"'
        if _rc {
            display as error `"file `f' already exists; add replace inside saving()"'
            exit 602
        }
    }
end

program define _tripcheck_exe, rclass
    args given
    local exe `"`given'"'
    if `"`exe'"' == "" local exe : env STATA
    if `"`exe'"' == "" {
        local sd "`c(sysdir_stata)'"
        if c(MP)      local cands "mp"
        else if c(SE) local cands "se"
        else          local cands "be ic"
        foreach e of local cands {
            local E = upper("`e'")
            * console Stata on macOS reports c(os) "Unix", so the app bundle
            * is tried on every system but Windows
            if c(os) == "Windows" local try `""`sd'Stata`E'-64.exe" "`sd'Stata`E'.exe""'
            else {
                local app "`sd'Stata`E'.app/Contents/MacOS"
                local try `""`app'/stata-`e'" "`app'/stata" "`sd'stata-`e'" "`sd'stata""'
            }
            foreach t of local try {
                if `"`exe'"' == "" {
                    capture confirm file `"`t'"'
                    if !_rc local exe `"`t'"'
                }
            }
        }
    }
    capture confirm file `"`exe'"'
    if _rc | `"`exe'"' == "" {
        display as error "tripcheck cannot find the Stata executable to start new batch runs;"
        display as error "give its full path in stata() or in the environment variable STATA"
        exit 601
    }
    return local exe `"`exe'"'
end

program define _tripcheck_work, rclass
    * Stata can reuse a tempfile name once the file is gone, so add a number
    * until the folder name is new
    tempfile tf
    local k 1
    local work `"`tf'_tripcheck`k'"'
    capture mkdir `"`work'"'
    while _rc & `k' < 1000 {
        local ++k
        local work `"`tf'_tripcheck`k'"'
        capture mkdir `"`work'"'
    }
    if _rc {
        display as error `"tripcheck cannot create a work folder in `c(tmpdir)'"'
        exit 693
    }
    return local work `"`work'"'
end

program define _tripcheck_cleanup
    args work
    * only ever removes a folder this command made
    if !strpos(`"`work'"', "_tripcheck") exit
    if c(os) == "Windows" {
        local w = subinstr(`"`work'"', "/", "\", .)
        shell rmdir /s /q "`w'"
    }
    else shell rm -rf "`work'"
end

* ---------------------------------------------------------------------------
* Mata: reading faults, planting them, running the checks, reading the logs
* ---------------------------------------------------------------------------
version 16.0
mata:
mata set matastrict on

// a text file as a column of lines, without line-end characters
string colvector _tc_lines(string scalar fn)
{
    string colvector L
    real scalar i, n
    L = cat(fn)
    for (i = 1; i <= rows(L); i++) {
        n = strlen(L[i])
        if (n > 0) {
            if (substr(L[i], n, 1) == char(13)) L[i] = substr(L[i], 1, n - 1)
        }
    }
    return(L)
}

void _tc_write(string scalar fn, string colvector L)
{
    real scalar fh, i
    if (fileexists(fn)) unlink(fn)
    fh = fopen(fn, "w")
    for (i = 1; i <= rows(L); i++) fput(fh, L[i])
    fclose(fh)
}

string scalar _tc_rtrim(string scalar s)
{
    real scalar n
    n = strlen(s)
    while (n > 0) {
        if (substr(s, n, 1) != " " & substr(s, n, 1) != char(9)) break
        n--
    }
    return(substr(s, 1, n))
}

// text that prints as itself in the Results window (braces escaped)
string scalar _tc_esc(string scalar s)
{
    string scalar t
    t = subinstr(s, "{", char(1))
    t = subinstr(t, "}", "{c )-}")
    return(subinstr(t, char(1), "{c -(}"))
}

string scalar _tc_cut(string scalar s, real scalar w)
{
    if (w < 8) w = 8
    if (strlen(s) <= w) return(s)
    return(substr(s, 1, w - 3) + "...")
}

real scalar _tc_now()
{
    return(clock(c("current_date") + " " + c("current_time"), "DMYhms"))
}

// the first word of a line and the text after it
void _tc_kw(string scalar s, string scalar kw, string scalar rest)
{
    real scalar p, q, n
    n = strlen(s)
    p = 1
    while (p <= n) {
        if (substr(s, p, 1) != " " & substr(s, p, 1) != char(9)) break
        p++
    }
    q = p
    while (q <= n) {
        if (substr(s, q, 1) == " " | substr(s, q, 1) == char(9)) break
        q++
    }
    kw = substr(s, p, q - p)
    while (q <= n) {
        if (substr(s, q, 1) != " " & substr(s, q, 1) != char(9)) break
        q++
    }
    rest = _tc_rtrim(substr(s, q, .))
}

void _tc_ferr(string scalar fn, real scalar i, string scalar msg)
{
    errprintf("faults file, line %g: %s\n", i, msg)
    errprintf("(%s)\n", fn)
    exit(198)
}

// faults file -> rows of (description, line, col, change, to, source, run code)
string matrix _tc_parse(string scalar fn, real scalar datamode)
{
    string colvector L
    string matrix F
    string scalar kw, rest, lab, chg, to, code
    real scalar i, open, hasch, hasto, start

    L = _tc_lines(fn)
    F = J(0, 7, "")
    open = 0
    lab = chg = to = code = ""
    hasch = hasto = start = 0
    for (i = 1; i <= rows(L); i++) {
        _tc_kw(L[i], kw, rest)
        if (kw == "") continue
        if (substr(kw, 1, 1) == "*" | substr(kw, 1, 2) == "//") continue
        if (kw == "fault") {
            if (open) F = F \ _tc_fclose(fn, start, lab, chg, to, code, hasch, hasto, datamode)
            if (rest == "") _tc_ferr(fn, i, "a fault line needs a short description after the word fault")
            open = 1
            start = i
            lab = rest
            chg = to = code = ""
            hasch = hasto = 0
        }
        else if (!open) {
            _tc_ferr(fn, i, "the first entry must start with a fault line")
        }
        else if (!datamode & kw == "change") {
            if (hasch) _tc_ferr(fn, i, "this fault already has a change line")
            if (rest == "") _tc_ferr(fn, i, "a change line needs the text to change")
            chg = rest
            hasch = 1
        }
        else if (!datamode & kw == "to") {
            if (!hasch | hasto) _tc_ferr(fn, i, "a to line must follow one change line")
            to = rest
            hasto = 1
        }
        else if (datamode & kw == "run") {
            if (rest == "") _tc_ferr(fn, i, "a run line needs a Stata command")
            if (code != "") code = code + char(10)
            code = code + rest
        }
        else {
            if (datamode) _tc_ferr(fn, i, "expected a fault or run line")
            else          _tc_ferr(fn, i, "expected a fault, change, or to line")
        }
    }
    if (open) F = F \ _tc_fclose(fn, start, lab, chg, to, code, hasch, hasto, datamode)
    if (rows(F) == 0) {
        errprintf("the faults file has no fault entries: %s\n", fn)
        exit(198)
    }
    return(F)
}

string rowvector _tc_fclose(string scalar fn, real scalar start, string scalar lab,
    string scalar chg, string scalar to, string scalar code, real scalar hasch,
    real scalar hasto, real scalar datamode)
{
    if (datamode) {
        if (code == "") _tc_ferr(fn, start, "this fault has no run line")
        return((lab, "", "", "", "", "file", code))
    }
    if (!hasch | !hasto) _tc_ferr(fn, start, "this fault needs a change line and a to line")
    if (chg == to) _tc_ferr(fn, start, "the change and to lines are the same")
    return((lab, "", "", chg, to, "file", ""))
}

// each change text must occur exactly once in the file
void _tc_locate(string matrix F, string colvector L, string scalar fname)
{
    real scalar k, i, p, n, line, col, from
    for (k = 1; k <= rows(F); k++) {
        n = line = col = 0
        for (i = 1; i <= rows(L); i++) {
            from = 1
            p = strpos(L[i], F[k, 4])
            while (p > 0) {
                n++
                line = i
                col = from + p - 1
                from = col + strlen(F[k, 4])
                p = strpos(substr(L[i], from, .), F[k, 4])
            }
        }
        if (n != 1) {
            errprintf("fault %g (%s): its change text occurs %g times in %s;\n", k, F[k, 1], n, fname)
            errprintf("the text must occur exactly once (add more of the line to make it unique)\n")
            errprintf("  change text: %s\n", F[k, 4])
            exit(198)
        }
        F[k, 2] = strofreal(line)
        F[k, 3] = strofreal(col)
    }
}

// mask text inside double quotes and comments, so operators there are left alone
string scalar _tc_mask(string scalar s)
{
    string scalar m, c
    real scalar j, n, inq
    m = s
    n = strlen(s)
    inq = 0
    for (j = 1; j <= n; j++) {
        c = substr(s, j, 1)
        if (!inq & c == "/" & substr(s, j, 2) == "//") {
            m = substr(m, 1, j - 1) + (n - j + 1) * "_"
            break
        }
        if (c == char(34)) {
            inq = !inq
            continue
        }
        if (inq) m = substr(m, 1, j - 1) + "_" + substr(m, j + 1, .)
    }
    return(m)
}

// the command on a line, after prefixes such as quietly and capture
string scalar _tc_cmd(string scalar s, string scalar arg)
{
    string rowvector T, P
    real scalar k
    P = ("qui", "quie", "quiet", "quietl", "quietly", "noi", "nois", "noisi",
         "noisil", "noisily", "cap", "capt", "captu", "captur", "capture")
    T = tokens(s)
    k = 1
    while (k <= cols(T)) {
        if (!anyof(P, T[k])) break
        k++
    }
    arg = ""
    if (k + 1 <= cols(T)) arg = T[k + 1]
    if (k <= cols(T)) return(T[k])
    return("")
}

// faults tripcheck writes itself: operators flipped and lines removed
string matrix _tc_autocode(string colvector L, real scalar isado)
{
    string matrix F
    string rowvector OLD, NEW, RM, CHK
    string scalar s, m, cmd, arg, t
    real scalar i, j, k, n, incom, contprev, contthis, found, skip
    cmd = arg = ""

    OLD = ("<=", ">=", "==", "!=", "~=", "&&", "||", " + ", " - ", " * ", " / ", "<", ">", "&", "|")
    NEW = ("<",  ">",  "!=", "==", "==", "||", "&&", " - ", " + ", " / ", " * ", "<=", ">=", "|", "&")
    RM  = ("replace", "drop", "keep", "markout", "return")
    if (isado) RM = RM, ("assert", "confirm", "error", "exit")
    // lines that are themselves checks (in a do-file that checks itself)
    // or messages are left alone
    CHK = ("display", "di", "dis", "disp", "displ", "displa", "version", "program", "end")
    if (!isado) CHK = CHK, ("assert", "confirm", "isid", "count", "rcof", "datasignature", "cf", "checksum")

    F = J(0, 7, "")
    incom = 0
    contprev = 0
    for (i = 1; i <= rows(L); i++) {
        s = L[i]
        t = strtrim(s)
        if (incom) {
            if (strpos(s, "*/")) incom = 0
            contprev = 0
            continue
        }
        if (strpos(s, "/*")) {
            if (!strpos(substr(s, strpos(s, "/*") + 2, .), "*/")) incom = 1
            contprev = 0
            continue
        }
        if (t == "" | substr(t, 1, 1) == "*" | substr(t, 1, 2) == "//") {
            contprev = 0
            continue
        }
        contthis = (substr(_tc_rtrim(s), -3, 3) == "///")
        if (!contprev) cmd = _tc_cmd(t, arg)
        skip = anyof(CHK, cmd)
        if (!skip) {
            m = _tc_mask(s)
            n = strlen(m)
            j = 1
            while (j <= n) {
                found = 0
                for (k = 1; k <= cols(OLD); k++) {
                    if (substr(m, j, strlen(OLD[k])) == OLD[k]) {
                        found = k
                        break
                    }
                }
                if (found) {
                    F = F \ (sprintf("line %g: %s became %s", i, strtrim(OLD[found]), strtrim(NEW[found])),
                             strofreal(i), strofreal(j), OLD[found], NEW[found], "auto", "")
                    j = j + strlen(OLD[found])
                }
                else j++
            }
            if (!contprev & !contthis & anyof(RM, cmd) & !strpos(s, "{") & !strpos(s, "}")) {
                if ((cmd != "exit" & cmd != "error") | strtoreal(arg) < .) {
                    F = F \ (sprintf("line %g removed (%s)", i, cmd), strofreal(i), "1", s, "", "auto", "")
                }
            }
        }
        contprev = contthis
    }
    return(F)
}

// defects tripcheck writes itself, from the variables' types and ranges
string matrix _tc_autodata(string rowvector V)
{
    string matrix D
    real scalar k, j, first, mn, mx
    real colvector x, idx
    string colvector sx
    string scalar q, big

    q = char(34)
    D = J(0, 7, "")
    D = D \ ("a record appears twice", "", "", "", "", "auto", "expand 2 in 1")
    D = D \ ("a record is missing", "", "", "", "", "auto", "drop in l")
    D = D \ ("no records", "", "", "", "", "auto", "drop in 1/l")
    for (k = 1; k <= cols(V); k++) {
        j = st_varindex(V[k])
        if (st_isstrvar(j)) {
            sx = st_sdata(., j)
            idx = selectindex(sx :!= "")
            if (rows(idx)) {
                first = idx[1]
                D = D \ (V[k] + ": an empty value", "", "", "", "", "auto",
                         sprintf("replace %s = %s%s in %g", V[k], q, q, first))
                D = D \ (V[k] + ": a trailing space", "", "", "", "", "auto",
                         sprintf("replace %s = %s + %s %s in %g", V[k], V[k], q, q, first))
            }
        }
        else {
            x = st_data(., j)
            idx = selectindex(x :< .)
            if (rows(idx)) {
                first = idx[1]
                mn = min(x[idx])
                mx = max(x[idx])
                big = strtrim(sprintf("%21.0g", 1000 * ceil(abs(mx) + 1)))
                D = D \ (V[k] + ": a missing value", "", "", "", "", "auto",
                         sprintf("replace %s = . in %g", V[k], first))
                D = D \ (V[k] + ": a value far too large", "", "", "", "", "auto",
                         sprintf("replace %s = %s in %g", V[k], big, first))
                if (mn >= 0) {
                    D = D \ (V[k] + ": a negative value", "", "", "", "", "auto",
                             sprintf("replace %s = -1 in %g", V[k], first))
                }
            }
            D = D \ (V[k] + ": stored as text", "", "", "", "", "auto",
                     sprintf("tostring %s, replace force", V[k]))
        }
        D = D \ (V[k] + ": variable dropped", "", "", "", "", "auto", "drop " + V[k])
    }
    return(D)
}

string colvector _tc_apply(string colvector L, string rowvector f)
{
    string colvector L2
    real scalar i, c
    L2 = L
    i = strtoreal(f[2])
    c = strtoreal(f[3])
    L2[i] = substr(L[i], 1, c - 1) + f[5] + substr(L[i], c + strlen(f[4]), .)
    return(L2)
}

// a copy whose command stops at once, to show the checks use this copy
string colvector _tc_control(string colvector L, real scalar isado, string scalar name)
{
    real scalar i, p
    string scalar w
    if (!isado) return("exit 9999" \ L)
    p = 0
    for (i = 1; i <= rows(L); i++) {
        if (ustrregexm(L[i], "^\s*pr(?:ogram|ogra|ogr|og|o)?\s+(?:(?:define|defin|defi|def|de)\s+)?([A-Za-z_][A-Za-z0-9_]*)")) {
            w = ustrregexs(1)
            if (w == "drop" | w == "dir" | w == "list") continue
            if (p == 0) p = i
            if (w == name) {
                p = i
                break
            }
        }
    }
    if (p == 0) return(J(0, 1, ""))
    if (p == rows(L)) return(L \ "exit 9999")
    return(L[|1 \ p|] \ "exit 9999" \ L[|p + 1 \ rows(L)|])
}

// classify a run by its log: caught, missed, not planted, or no result
void _tc_classify(string colvector G, real scalar datamode, string scalar res,
    real scalar rc, string scalar msg)
{
    real scalar i, last, first, planted, ended
    string scalar s
    planted = !datamode
    ended = 0
    for (i = 1; i <= rows(G); i++) {
        s = _tc_rtrim(G[i])
        if (s == "TRIPCHECK-PLANTED") planted = 1
        if (s == "TRIPCHECK-END") ended = 1
    }
    rc = .
    msg = ""
    if (ended) {
        res = "missed"
        return
    }
    last = 0
    for (i = rows(G); i >= 1; i--) {
        if (ustrregexm(_tc_rtrim(G[i]), "^r\([0-9]+\);$")) {
            last = i
            break
        }
    }
    if (!last) {
        res = "no result"
        return
    }
    first = last
    for (i = last - 1; i >= 1; i--) {
        s = _tc_rtrim(G[i])
        if (s == "" | s == "end of do-file") continue
        if (ustrregexm(s, "^r\([0-9]+\);$")) {
            first = i
            continue
        }
        break
    }
    (void) ustrregexm(_tc_rtrim(G[first]), "^r\(([0-9]+)\);$")
    rc = strtoreal(ustrregexs(1))
    for (i = first - 1; i >= 1; i--) {
        s = _tc_rtrim(G[i])
        if (s == "") continue
        if (substr(s, 1, 2) != ". " & !ustrregexm(s, "^ *[0-9]+\. ")) msg = strtrim(s)
        break
    }
    res = planted ? "caught" : "not planted"
}

// one batch run of trial.do in the work folder
void _tc_run(string scalar work, string scalar exe, real scalar tlim, string scalar perl,
    real scalar win, real scalar datamode, string scalar res, real scalar rc,
    string scalar msg, real scalar secs, string scalar keeplog)
{
    string scalar q, cmd, logf
    real scalar t0, r
    q = char(34)
    logf = work + "/trial.log"
    if (fileexists(logf)) unlink(logf)
    if (win) {
        cmd = "shell cd /d " + q + subinstr(work, "/", "\") + q + " && " + q + exe + q + " /e do trial.do"
    }
    else {
        cmd = "shell cd " + q + work + q + " && "
        if (tlim > 0 & perl != "") cmd = cmd + perl + " -e 'alarm shift; exec @ARGV' " + strofreal(tlim) + " "
        cmd = cmd + q + exe + q + " -b do trial.do > /dev/null 2>&1"
    }
    t0 = _tc_now()
    r = _stata(cmd, 1)
    secs = (_tc_now() - t0) / 1000
    if (r) {
        res = "no result"
        rc = .
        msg = "the shell command that starts Stata failed"
        return
    }
    if (!fileexists(logf)) {
        res = "no result"
        rc = .
        msg = "no log: the batch run did not start"
        return
    }
    _tc_classify(_tc_lines(logf), datamode, res, rc, msg)
    if (res == "no result") {
        if (tlim > 0 & secs >= tlim) msg = sprintf("stopped at the time limit (%g seconds)", tlim)
        else msg = "the log has no ending; the run stopped early"
    }
    if (keeplog != "") _tc_write(keeplog, _tc_lines(logf))
}

string colvector _tc_trialdo(real scalar datamode, real scalar isado, string scalar cwd,
    string scalar work, string scalar copydir, string scalar runfile, string scalar tests,
    string scalar code)
{
    string colvector T
    string scalar q
    q = char(34)
    T = "* written by tripcheck for one run; the work folder is temporary"
    if (!datamode & isado) T = T \ ("adopath ++ " + q + copydir + q)
    T = T \ ("cd " + q + cwd + q)
    if (datamode) {
        T = T \ ("use " + q + work + "/clean.dta" + q + ", clear")
        if (code != "") T = T \ _tc_split(code)
        T = T \ ("display " + q + "TRIP" + q + " " + q + "CHECK-PLANTED" + q)
        T = T \ ("do " + q + tests + q)
    }
    else {
        if (!isado) T = T \ ("do " + q + runfile + q)
        if (tests != "") T = T \ ("do " + q + tests + q)
    }
    T = T \ ("display " + q + "TRIP" + q + " " + q + "CHECK-END" + q)
    return(T)
}

// split text at line feeds
string colvector _tc_split(string scalar s)
{
    string colvector T
    string scalar r
    real scalar p
    T = J(0, 1, "")
    r = s
    p = strpos(r, char(10))
    while (p > 0) {
        T = T \ substr(r, 1, p - 1)
        r = substr(r, p + 1, .)
        p = strpos(r, char(10))
    }
    return(T \ r)
}

void _tc_main(real scalar datamode)
{
    external string matrix __tripcheck_R
    pointer(string matrix) scalar pA
    string matrix F, A, R
    string colvector L, Lc, Lf
    string scalar target, tname, tests, testsrun, faults, work, copydir, cwd, exe, perl
    string scalar res, msg, runfile, what, logdir, keeplog, missedlist, fdesc, colname, was, now, rcs
    real scalar isado, auto, dolist, keep, win, tlim, i, k, rc, secs, ncaught, nmissed
    real scalar nnot, nnone, cleansecs, lw, w
    real rowvector only, sel

    isado   = datamode ? 0 : strtoreal(st_local("isado"))
    auto    = st_local("auto") != ""
    dolist  = st_local("list") != ""
    keep    = st_local("keep") != ""
    win     = strtoreal(st_local("win"))
    perl    = st_local("perl")
    tlim    = strtoreal(st_local("timelimit"))
    faults  = st_local("faults")
    work    = st_local("work")
    cwd     = st_local("cwd")
    exe     = st_local("exe")
    lw      = c("linesize")

    // the faults, numbered in the order listed
    F = J(0, 7, "")
    if (datamode) {
        tests = st_local("checks")
        if (faults != "") F = _tc_parse(faults, 1)
        if (auto) {
            pA = findexternal("__tripcheck_A")
            A = *pA
            F = F \ A
        }
        what = "defects"
    }
    else {
        target = st_local("target")
        tname  = st_local("tname")
        tests  = st_local("tests")
        L = _tc_lines(target)
        if (faults != "") {
            F = _tc_parse(faults, 0)
            _tc_locate(F, L, tname)
        }
        if (auto) F = F \ _tc_autocode(L, isado)
        what = "faults"
    }
    if (rows(F) == 0) {
        errprintf("no %s to plant: auto found nothing to change\n", what)
        exit(198)
    }
    sel = 1..rows(F)
    if (st_local("only") != "") {
        only = strtoreal(tokens(st_local("only")))
        if (max(only) > rows(F)) {
            errprintf("only(): there are %g %s; %g is out of range\n", rows(F), what, max(only))
            exit(198)
        }
        sel = only
    }

    // list them and stop
    if (dolist) {
        printf("\n")
        if (datamode) {
            printf("{txt}  %3s  %-32s  %s\n", "#", "Defect", "Stata code that plants it")
            printf("{txt}  {hline 3}  {hline 32}  {hline 26}\n")
            for (k = 1; k <= cols(sel); k++) {
                i = sel[k]
                printf("{txt}  %3.0f  %-32s  {res}%s\n", i, _tc_esc(_tc_cut(F[i, 1], 32)),
                    _tc_esc(_tc_cut(subinstr(F[i, 7], char(10), "; "), max((lw - 43, 20)))))
            }
        }
        else {
            printf("{txt}  %3s  %4s  %s\n", "#", "Line", "Fault")
            printf("{txt}  {hline 3}  {hline 4}  {hline 40}\n")
            for (k = 1; k <= cols(sel); k++) {
                i = sel[k]
                printf("{txt}  %3.0f  %4s  %s\n", i, F[i, 2], _tc_esc(_tc_cut(F[i, 1], max((lw - 15, 20)))))
            }
        }
        st_local("tc_N", strofreal(cols(sel)))
        return
    }

    copydir = st_local("copydir")
    logdir = work + "/logs"
    if (keep) mkdir(logdir)
    if (!datamode) {
        if (isado) {
            runfile = ""
            testsrun = tests
            if (pathbasename(tests) != "" & fileexists(copydir + "/" + pathbasename(tests))) {
                // tests beside the command run from the copy too
                if (_tc_samedir(tests, target)) testsrun = copydir + "/" + pathbasename(tests)
            }
            _tc_write(work + "/trial.do", _tc_trialdo(0, 1, copydir, work, copydir, "", testsrun, ""))
        }
        else {
            runfile = copydir + "/" + tname
            _tc_write(work + "/trial.do", _tc_trialdo(0, 0, cwd, work, copydir, runfile, tests, ""))
        }
    }

    // clean run: the checks must pass before any fault is planted
    if (datamode) {
        printf("\n{txt}tripcheck data: {res}%s{txt}, run on ", _tc_esc(pathbasename(tests)))
        if (st_local("data") != "") printf("{res}%s\n", _tc_esc(pathbasename(st_local("data"))))
        else printf("the data in memory\n")
        _tc_write(work + "/trial.do", _tc_trialdo(1, 0, cwd, work, "", "", tests, ""))
    }
    else {
        printf("\n{txt}tripcheck code: {res}%s{txt}", _tc_esc(tname))
        if (tests != "") printf(", tested by {res}%s", _tc_esc(pathbasename(tests)))
        printf("\n")
        _tc_write(isado ? copydir + "/" + tname : runfile, L)
    }
    displayflush()
    st_local("_tc_ran", "1")
    keeplog = keep ? logdir + "/clean.log" : ""
    _tc_run(work, exe, 0, perl, win, datamode, res, rc, msg, secs, keeplog)
    cleansecs = secs
    if (res != "missed") {
        st_local("_tc_keepwork", "1")
        _tc_write(work + "/clean.log", _tc_lines(work + "/trial.log"))
        errprintf("the checks fail before any fault is planted, so tripcheck cannot test them\n")
        if (rc < .) errprintf("the clean run stopped with r(%g)%s\n", rc, msg != "" ? ": " + msg : "")
        else errprintf("%s\n", msg)
        errprintf("read clean.log in the work folder, fix the checks, and run tripcheck again\n")
        exit(9)
    }

    // control run: with everything disabled, the checks must stop
    if (datamode) {
        _tc_write(work + "/trial.do", _tc_trialdo(1, 0, cwd, work, "", "", tests, "drop _all"))
    }
    else {
        Lc = _tc_control(L, isado, subinstr(tname, ".ado", ""))
        if (rows(Lc) == 0) {
            errprintf("no program line found in %s\n", tname)
            exit(198)
        }
        _tc_write(isado ? copydir + "/" + tname : runfile, Lc)
    }
    keeplog = keep ? logdir + "/control.log" : ""
    _tc_run(work, exe, 0, perl, win, datamode, res, rc, msg, secs, keeplog)
    if (res == "missed") {
        st_local("_tc_keepwork", "1")
        if (datamode) {
            errprintf("the checks still pass after every variable is dropped, so they do not check\n")
            errprintf("the data in memory; a checks file must not load data of its own\n")
        }
        else if (isado) {
            errprintf("the tests still pass when %s stops at its first line, so they do not run\n", tname)
            errprintf("the copy tripcheck plants faults in; call the command by name and do not\n")
            errprintf("load it from another folder (adopath ++, run, or do with a path)\n")
        }
        else {
            errprintf("the checks still pass when %s stops at its first line\n", tname)
        }
        exit(9)
    }

    // the time limit for each run
    if (tlim == 0 & !win & perl != "") tlim = max((60, ceil(10 * cleansecs)))

    printf("{txt}Clean run: the checks pass. Planting %g %s, one at a time.\n\n", cols(sel),
        cols(sel) == 1 ? substr(what, 1, strlen(what) - 1) : what)
    if (datamode) {
        colname = "Defect"
        printf("{txt}  %3s  %-9s  %-7s  %s\n", "#", "Result", "Stopped", colname)
        printf("{txt}  {hline 3}  {hline 9}  {hline 7}  {hline 26}\n")
    }
    else {
        colname = "Fault"
        printf("{txt}  %3s  %4s  %-9s  %-7s  %s\n", "#", "Line", "Result", "Stopped", colname)
        printf("{txt}  {hline 3}  {hline 4}  {hline 9}  {hline 7}  {hline 22}\n")
    }
    displayflush()

    R = J(cols(sel), 10, "")
    ncaught = nmissed = nnot = nnone = 0
    missedlist = ""
    for (k = 1; k <= cols(sel); k++) {
        i = sel[k]
        if (datamode) {
            _tc_write(work + "/trial.do", _tc_trialdo(1, 0, cwd, work, "", "", tests, F[i, 7]))
        }
        else {
            _tc_write(isado ? copydir + "/" + tname : runfile, _tc_apply(L, F[i, .]))
        }
        keeplog = keep ? logdir + sprintf("/fault_%03.0f.log", i) : ""
        _tc_run(work, exe, tlim, perl, win, datamode, res, rc, msg, secs, keeplog)
        if (res == "caught") ncaught++
        else if (res == "missed") {
            nmissed++
            missedlist = missedlist + (missedlist == "" ? "" : " ") + strofreal(i)
        }
        else if (res == "not planted") nnot++
        else nnone++
        fdesc = F[i, 1]
        if (datamode) {
            w = max((lw - 29, 20))
            printf("{txt}  %3.0f  {res}%-9s{txt}  %-7s  %s\n", i, res == "not planted" ? "error" : res,
                rc < . ? sprintf("r(%g)", rc) : "", _tc_esc(_tc_cut(fdesc, w)))
        }
        else {
            w = max((lw - 35, 20))
            printf("{txt}  %3.0f  %4s  {res}%-9s{txt}  %-7s  %s\n", i, F[i, 2], res,
                rc < . ? sprintf("r(%g)", rc) : "", _tc_esc(_tc_cut(fdesc, w)))
        }
        displayflush()
        // was and now: whole lines for faults tripcheck wrote itself
        if (!datamode & F[i, 6] == "auto") {
            Lf = _tc_apply(L, F[i, .])
            was = strtrim(L[strtoreal(F[i, 2])])
            now = strtrim(Lf[strtoreal(F[i, 2])])
        }
        else {
            was = F[i, 4]
            now = F[i, 5]
        }
        rcs = ""
        if (rc < .) rcs = strofreal(rc)
        R[k, .] = (strofreal(i), F[i, 1], F[i, 2], was, now, F[i, 7], res, rcs, msg, strofreal(secs))
    }
    if (!datamode) _tc_write(isado ? copydir + "/" + tname : runfile, L)

    // summary
    printf("\n{txt}Caught {res}%g{txt} of {res}%g{txt} %s.", ncaught, cols(sel),
        cols(sel) == 1 ? substr(what, 1, strlen(what) - 1) : what)
    if (nmissed) printf(" Missed: {res}%s{txt}.", missedlist)
    printf("\n")
    if (nnot) printf("{err}%g %s could not be planted (%s Stata code failed); see saving() or keep.\n", nnot,
        nnot == 1 ? substr(what, 1, strlen(what) - 1) : what, nnot == 1 ? "its" : "their")
    if (nnone) printf("{err}%g %s gave no result (time limit or an early stop); see saving() or keep.\n", nnone,
        nnone == 1 ? "run" : "runs")
    if (nmissed) {
        printf("\n{txt}Missed %s (the checks passed with each one in place):\n", what)
        for (k = 1; k <= cols(sel); k++) {
            if (R[k, 7] != "missed") continue
            i = sel[k]
            printf("{txt}  %3.0f  %s\n", i, _tc_esc(_tc_cut(F[i, 1], lw - 7)))
            if (datamode) {
                printf("{txt}       code: {res}%s\n", _tc_esc(_tc_cut(subinstr(F[i, 7], char(10), "; "), lw - 14)))
            }
            else if (F[i, 6] == "auto" & F[i, 5] == "") {
                printf("{txt}       line: {res}%s\n", _tc_esc(_tc_cut(R[k, 4], lw - 14)))
            }
            else {
                printf("{txt}       was:  {res}%s\n", _tc_esc(_tc_cut(R[k, 4], lw - 14)))
                printf("{txt}       now:  {res}%s\n", _tc_esc(_tc_cut(R[k, 5], lw - 14)))
            }
        }
    }

    __tripcheck_R = R
    st_local("tc_N", strofreal(cols(sel)))
    st_local("tc_caught", strofreal(ncaught))
    st_local("tc_missed", strofreal(nmissed))
    st_local("tc_notplanted", strofreal(nnot))
    st_local("tc_noresult", strofreal(nnone))
    st_local("tc_missedlist", missedlist)
}

real scalar _tc_samedir(string scalar a, string scalar b)
{
    string scalar da, db, na, nb
    pathsplit(a, da, na)
    pathsplit(b, db, nb)
    return(da == db)
}

// the results as a dataset (for saving())
void _tc_tostata(real scalar datamode)
{
    external string matrix __tripcheck_R
    string matrix R
    real scalar n
    R = __tripcheck_R
    n = rows(R)
    stata("clear")
    st_addobs(n)
    (void) st_addvar("int", "fault")
    st_store(., "fault", strtoreal(R[., 1]))
    (void) st_addvar("strL", "description")
    st_sstore(., "description", R[., 2])
    if (!datamode) {
        (void) st_addvar("int", "line")
        st_store(., "line", strtoreal(R[., 3]))
        (void) st_addvar("strL", "was")
        st_sstore(., "was", R[., 4])
        (void) st_addvar("strL", "now")
        st_sstore(., "now", R[., 5])
    }
    else {
        (void) st_addvar("strL", "code")
        st_sstore(., "code", R[., 6])
    }
    (void) st_addvar("str11", "result")
    st_sstore(., "result", R[., 7])
    (void) st_addvar("int", "rc")
    st_store(., "rc", strtoreal(R[., 8]))
    (void) st_addvar("strL", "message")
    st_sstore(., "message", R[., 9])
    (void) st_addvar("double", "seconds")
    st_store(., "seconds", strtoreal(R[., 10]))
    stata("label variable fault " + char(34) + "fault number, as tripcheck lists it" + char(34))
    stata("label variable description " + char(34) + "what the fault does" + char(34))
    if (!datamode) {
        stata("label variable line " + char(34) + "line of the file the fault is in" + char(34))
        stata("label variable was " + char(34) + "text before the fault" + char(34))
        stata("label variable now " + char(34) + "text with the fault planted" + char(34))
    }
    else stata("label variable code " + char(34) + "Stata code that plants the defect" + char(34))
    stata("label variable result " + char(34) + "caught, missed, not planted, or no result" + char(34))
    stata("label variable rc " + char(34) + "return code the run stopped with" + char(34))
    stata("label variable message " + char(34) + "error message the run stopped with" + char(34))
    stata("label variable seconds " + char(34) + "seconds the run took" + char(34))
}

end
