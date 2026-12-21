{smcl}
{* *! version 0.1.1  2026-12-09}{...}
{vieweralsosee "[D] assert" "help assert"}{...}
{vieweralsosee "[P] rcof" "help rcof"}{...}
{vieweralsosee "[D] datasignature" "help datasignature"}{...}
{vieweralsosee "driftcheck" "help driftcheck"}{...}
{viewerjumpto "Syntax" "tripcheck##syntax"}{...}
{viewerjumpto "Description" "tripcheck##description"}{...}
{viewerjumpto "Options" "tripcheck##options"}{...}
{viewerjumpto "The faults file" "tripcheck##faultsfile"}{...}
{viewerjumpto "Faults tripcheck writes itself" "tripcheck##auto"}{...}
{viewerjumpto "What the output shows" "tripcheck##output"}{...}
{viewerjumpto "Remarks" "tripcheck##remarks"}{...}
{viewerjumpto "Examples" "tripcheck##examples"}{...}
{viewerjumpto "Stored results" "tripcheck##results"}{...}
{viewerjumpto "References" "tripcheck##references"}{...}
{viewerjumpto "Author" "tripcheck##author"}{...}

{title:Title}

{p2colset 5 18 20 2}{...}
{p2col :{cmd:tripcheck} {hline 2}}Plant one fault at a time and see whether your checks catch it{p_end}
{p2colreset}{...}


{marker syntax}{...}
{title:Syntax}

{pstd}Faults in code: a do-file, or an ado-file and the do-file that tests it

{p 8 16 2}
{cmd:tripcheck code using} {it:filename}{cmd:,}
[{cmd:faults(}{it:faultsfile}{cmd:)}] [{cmd:auto}]
[{cmd:tests(}{it:testsfile}{cmd:)} {it:options}]

{pstd}Defects in data: the data in memory, or a {cmd:.dta} file, and the do-file that checks it

{p 8 16 2}
{cmd:tripcheck data using} {it:checksfile}{cmd:,}
[{cmd:faults(}{it:faultsfile}{cmd:)}] [{cmd:auto}]
[{cmd:data(}{it:filename}{cmd:)} {cmd:vars(}{varlist}{cmd:)} {it:options}]

{pstd}Each form needs {cmd:faults()}, {cmd:auto}, or both.

{synoptset 32 tabbed}{...}
{synopthdr}
{synoptline}
{syntab :What to plant}
{synopt :{cmd:faults(}{it:faultsfile}{cmd:)}}a text file of faults or defects you wrote; see {help tripcheck##faultsfile:the faults file}{p_end}
{synopt :{cmd:auto}}add the faults or defects {cmd:tripcheck} writes itself; see {help tripcheck##auto:auto}{p_end}
{synopt :{cmd:vars(}{varlist}{cmd:)}}({cmd:data} only) the variables {cmd:auto} plants defects in; default is all{p_end}
{synopt :{cmd:only(}{it:numlist}{cmd:)}}run only these faults, numbered as {cmd:list} shows them{p_end}

{syntab :What to run}
{synopt :{cmd:tests(}{it:testsfile}{cmd:)}}({cmd:code} only) the do-file that tests the file; required for an ado-file{p_end}
{synopt :{cmd:data(}{it:filename}{cmd:)}}({cmd:data} only) the dataset to plant defects in; default is the data in memory{p_end}
{synopt :{cmd:stata(}{it:path}{cmd:)}}the Stata executable for the batch runs; found automatically when omitted{p_end}
{synopt :{cmd:timelimit(}{it:#}{cmd:)}}seconds each run may take; default is ten times the clean run, at least 60{p_end}

{syntab :Output}
{synopt :{cmd:list}}list the faults and their numbers; run nothing{p_end}
{synopt :{cmd:saving(}{it:filename}[{cmd:, replace}]{cmd:)}}save the results, one row per fault, as a dataset{p_end}
{synopt :{cmd:keep}}keep the work folder, with a log of every run{p_end}
{synoptline}


{marker description}{...}
{title:Description}

{pstd}
An {helpb assert} line, a test battery, or a set of data checks protects you
only if it stops the run when something is wrong.  {cmd:tripcheck} tests
that.  It plants one fault at a time, in your code or in your data, runs your
checks in a new batch session of Stata, and reports which faults the checks
caught and which they missed.  For each missed fault, you can add a check
that would stop the run.

{pstd}
{cmd:tripcheck code} plants faults in a do-file or an ado-file.  For a
do-file that contains its own checks (a pipeline step with {cmd:assert}
lines, say), it runs the faulty do-file.  For an ado-file, it runs the
do-file you name in {cmd:tests()}, which must call the command by name.  A
fault changes one piece of text: a {cmd:<} becomes {cmd:<=}, a line goes
missing, a denominator drops out of a formula.

{pstd}
{cmd:tripcheck data} plants defects in a dataset and runs a do-file of
checks on each faulty copy: a duplicate record, a missing value, a value far
too large, a number stored as text, a dropped variable.  The checks file
must work on the data in memory and must not load data of its own.

{pstd}
Before it plants anything, {cmd:tripcheck} runs your checks on the clean file
or data, which must pass.  It then runs them once with the code disabled (or,
for data, with every variable dropped), which must fail.  This control run
shows that the checks use the copy {cmd:tripcheck} plants faults in.
{cmd:tripcheck} never changes your files.  It plants every fault in a copy in
a temporary folder.


{marker options}{...}
{title:Options}

{phang}
{cmd:faults(}{it:faultsfile}{cmd:)} names a text file of faults (for
{cmd:code}) or defects (for {cmd:data}) that you wrote, or that an AI
assistant drafted for you to review.  See
{help tripcheck##faultsfile:the faults file} for its format.

{phang}
{cmd:auto} adds the faults {cmd:tripcheck} writes itself, from the text of
the file or the types and ranges of the variables; see
{help tripcheck##auto:below}.  {cmd:faults()} and {cmd:auto} may be combined;
the file's faults are numbered first.

{phang}
{cmd:vars(}{varlist}{cmd:)} limits the defects {cmd:auto} writes to these
variables.  The record-level defects (a duplicate record, a missing record,
no records) are always included.

{phang}
{cmd:only(}{it:numlist}{cmd:)} runs a subset, for example to rerun the
faults that were missed after you add a check.  The numbers are those that
{cmd:list} shows.

{phang}
{cmd:tests(}{it:testsfile}{cmd:)} names the do-file of tests.  It is required
when {it:filename} is an ado-file.  The tests must call the command by name
and must not load it by path (with {cmd:run}, {cmd:do}, or
{cmd:adopath ++} pointing at another folder), or the faulty copy would never
run.  For a do-file, {cmd:tests()} is optional; when given, it runs after the
faulty do-file, so it can check what the do-file made.

{phang}
{cmd:data(}{it:filename}{cmd:)} names a {cmd:.dta} file to plant defects in.
Without it, {cmd:tripcheck data} uses the data in memory.  Either way, the
data in memory are unchanged when the command ends.

{phang}
{cmd:stata(}{it:path}{cmd:)} gives the full path of the Stata executable for
the batch runs.  Without it, {cmd:tripcheck} uses the environment variable
{cmd:STATA} if it is set, and otherwise looks in {cmd:c(sysdir_stata)} for
the executable that matches the running edition (on a Mac, for example,
{cmd:StataMP.app/Contents/MacOS/stata-mp}).

{phang}
{cmd:timelimit(}{it:#}{cmd:)} sets the seconds a run may take before it is
stopped and reported as {cmd:no result}.  A fault can make a loop run
forever, and the limit stops it.  The default, {cmd:timelimit(0)}, sets the
limit to ten times the clean run, and at least 60 seconds.  The clean run and
the control run have no limit.  The limit works on macOS and Linux, where it uses
{cmd:perl}; on Windows, runs have no limit.

{phang}
{cmd:list} lists the faults with their numbers and line numbers and runs
nothing.  Use it to read what {cmd:auto} will plant before you spend the
time.

{phang}
{cmd:saving(}{it:filename}[{cmd:, replace}]{cmd:)} saves the results as a
dataset with one row per fault: the number, description, line, the text
before and after the fault (or the Stata code that plants a defect), the
result, the return code and error message the run stopped with, and the
seconds it took.

{phang}
{cmd:keep} keeps the work folder and a log of every run in its {cmd:logs}
subfolder ({cmd:clean.log}, {cmd:control.log}, {cmd:fault_001.log}, and so
on).  Without {cmd:keep}, the folder is removed, unless a clean or control
run failed, in which case it is kept so you can read why.


{marker faultsfile}{...}
{title:The faults file}

{pstd}
A faults file is plain text.  Each fault starts with a {cmd:fault} line that
describes it in a few words.  For {cmd:tripcheck code}, a {cmd:change} line
gives text to find in the file and a {cmd:to} line gives what to put in its
place:

        {cmd:* rateshrink_faults.txt}
        {cmd:fault  reliability leaves out beta}
        {cmd:change `denominator'/(`denominator' + `a' + `b')}
        {cmd:to     `denominator'/(`denominator' + `a')}

        {cmd:fault  missing values are kept}
        {cmd:change markout `touse' `success' `denominator'}
        {cmd:to     markout `touse'}

{pstd}
The {cmd:change} text must occur exactly once in the file; if it occurs more
often, copy more of the line.  An empty {cmd:to} line removes the text.  The
text is taken literally, after the spaces that follow the keyword; spaces at
the end of a line are ignored.

{pstd}
For {cmd:tripcheck data}, one or more {cmd:run} lines give the Stata code
that plants the defect in the data:

        {cmd:fault  a wage recorded in cents}
        {cmd:run    replace wage = wage * 100 in 1}

        {cmd:fault  two workers share an id}
        {cmd:run    replace idcode = idcode[2] in 1}

{pstd}
Lines that start with {cmd:*} or {cmd://}, and blank lines, are ignored.
A defect whose code fails (a misspelled variable, say) appears as
{cmd:error} in the table; {cmd:saving()} stores its result as
{cmd:not planted}, and {cmd:r(notplanted)} counts it.

{pstd}
You can ask an AI assistant to draft faults that look like real mistakes,
such as faults a careful reviewer could miss.  Review its list, then run
{cmd:tripcheck} to see which ones your checks catch.


{marker auto}{...}
{title:Faults tripcheck writes itself}

{pstd}
In code, {cmd:auto} makes one fault for each of these it finds outside
strings and comments: a comparison flipped at its boundary ({cmd:<} and
{cmd:<=}, {cmd:>} and {cmd:>=}), an equality reversed ({cmd:==} and
{cmd:!=}), {cmd:&} and {cmd:|} swapped, and a spaced {cmd:+}, {cmd:-},
{cmd:*}, or {cmd:/} swapped with its opposite.  It also removes, one at a
time, each line that runs {cmd:replace}, {cmd:drop}, {cmd:keep},
{cmd:markout}, or {cmd:return}, and in an ado-file each {cmd:assert},
{cmd:confirm}, {cmd:error} {it:#}, or {cmd:exit} {it:#} line.  In a do-file
that checks itself, the check lines ({cmd:assert}, {cmd:confirm},
{cmd:isid}, {cmd:count}, and the like) and {cmd:display} lines are left
alone.

{pstd}
In data, {cmd:auto} plants: a duplicate record, a missing record, and no
records; and for each numeric variable, a missing value, a value far too
large (about 1,000 times the largest value), a negative value (when the variable has none), the
variable stored as text, and the variable dropped.  For a string variable, it
plants an empty value, a trailing space, and the variable dropped.


{marker output}{...}
{title:What the output shows}

{pstd}
Each fault gets one row: its number, its line (for code), the result, the
return code the run stopped with, and the description.  The results are:

{p2colset 9 24 26 2}{...}
{p2col :{cmd:caught}}the checks stopped the run; the Stopped column gives the return code ({cmd:r(9)} is a failed {cmd:assert}){p_end}
{p2col :{cmd:missed}}the checks passed with the fault in place{p_end}
{p2col :{cmd:error}}({cmd:data} only) the code that plants the defect failed; {cmd:saving()} stores this result as {cmd:not planted}{p_end}
{p2col :{cmd:no result}}the run hit the time limit or stopped without a log{p_end}
{p2colreset}{...}

{pstd}
The summary counts the faults caught and lists the missed ones with the text
before and after the change, so you can see what a new check must detect.


{marker remarks}{...}
{title:Remarks}

{pstd}
{bf:How a run works.}  For each fault, {cmd:tripcheck} writes the faulty copy
into a temporary work folder, writes a short do-file that runs your checks,
and starts a new batch session of Stata on it.  It reads each run's log to
classify the run, because batch Stata exits with code 0 even when a do-file
stops with an error.  A run passes when the log reaches its last line.
Because every run starts a new session, nothing left over from one fault
reaches the next.  Each new session runs your {cmd:profile.do}, as any Stata
session does.  A {cmd:set} command that you typed in your own session has no
effect in the new sessions.

{pstd}
{bf:Where the runs happen.}  For an ado-file, the tests run in a copy of
the folder that contains the command (its files only; subfolders are not
copied), with that
copy first on the ado-path, so files the tests read beside the command are
found.  For a do-file, the faulty copy runs from your current working
directory, as {cmd:do} would run it.  For data, the checks run from your
current working directory.

{pstd}
{bf:Each missed fault needs a decision.}  Some faults do not change
the result on the data your checks use: a {cmd:<} that becomes {cmd:<=}
makes no difference when no value in the data equals the boundary.  Such a fault
cannot be caught by any check on those data.  Decide for each missed fault
whether it matters; if it does, add a check, often a test case that puts a
value on the boundary, and rerun with {cmd:only()}.

{pstd}
{bf:When tripcheck stops.}  {cmd:tripcheck} exits with {cmd:r(9)} when the
checks fail on the clean file or data, or still pass in the control run; with
{cmd:r(198)} for an error in the faults file or the options; with
{cmd:r(601)} when a file is not found; and with {cmd:r(602)} when the
{cmd:saving()} file exists and {cmd:replace} is not given.  Missed faults do
not stop it: it exits with code 0 and stores the counts in {cmd:r()}.  To make
a pipeline stop when a fault is missed, add {cmd:assert r(missed) == 0} after
the command.

{pstd}
{bf:Time.}  Each run starts Stata, so a run of 50 faults on a test battery
that takes 2 seconds takes a few minutes.  Use {cmd:list} first, and
{cmd:only()} or {cmd:vars()} to narrow the set.

{pstd}
{bf:Tested on.}  macOS, with Stata 16.1 and StataNow 19.5, each with
{cmd:varabbrev} on and off.  On Windows the batch runs use
{cmd:Stata}{it:XX}{cmd:-64.exe /e}; that path has not been tested.


{marker examples}{...}
{title:Examples}

{pstd}The example files ship with the package; {cmd:net get} copies them to the working directory.{p_end}
{phang2}{cmd:. net get tripcheck, from("https://raw.githubusercontent.com/ericabooth/tripcheck-stata-public/main/")}{p_end}

{pstd}A pipeline step with its own tripwires, and three faults to plant in it{p_end}
{phang2}{cmd:. type tripcheck_step.do}{p_end}
{phang2}{cmd:. type tripcheck_faults.txt}{p_end}
{phang2}{cmd:. tripcheck code using tripcheck_step.do, faults(tripcheck_faults.txt)}{p_end}

{pstd}Add the faults tripcheck writes itself; list them first{p_end}
{phang2}{cmd:. tripcheck code using tripcheck_step.do, auto list}{p_end}
{phang2}{cmd:. tripcheck code using tripcheck_step.do, faults(tripcheck_faults.txt) auto}{p_end}

{pstd}Checks on the input data, and defects planted in the data in memory{p_end}
{phang2}{cmd:. sysuse nlsw88, clear}{p_end}
{phang2}{cmd:. type tripcheck_checks.do}{p_end}
{phang2}{cmd:. tripcheck data using tripcheck_checks.do, auto vars(wage)}{p_end}
{phang2}{cmd:. tripcheck data using tripcheck_checks.do, faults(tripcheck_defects.txt)}{p_end}

{pstd}An ado-file and its test battery, keeping the results: the {cmd:rateshrink} command and its tests, copied from GitHub into an empty folder ({cmd:auto} writes 86 faults, so this takes a few minutes){p_end}
{phang2}{cmd:. local rs "https://raw.githubusercontent.com/ericabooth/rateshrink-stata-public/main"}{p_end}
{phang2}{cmd:. copy "`rs'/rateshrink.ado" rateshrink.ado, replace}{p_end}
{phang2}{cmd:. copy "`rs'/test_rateshrink.do" test_rateshrink.do, replace}{p_end}
{phang2}{cmd:. tripcheck code using rateshrink.ado, tests(test_rateshrink.do) auto saving(trips, replace)}{p_end}
{phang2}{cmd:. use trips, clear}{p_end}
{phang2}{cmd:. list fault line description if result == "missed"}{p_end}


{marker results}{...}
{title:Stored results}

{pstd}{cmd:tripcheck} stores the following in {cmd:r()}:

{synoptset 20 tabbed}{...}
{p2col 5 20 24 2: Scalars}{p_end}
{synopt:{cmd:r(N)}}number of faults run (or listed){p_end}
{synopt:{cmd:r(caught)}}faults the checks caught{p_end}
{synopt:{cmd:r(missed)}}faults the checks missed{p_end}
{synopt:{cmd:r(notplanted)}}({cmd:data}) defects whose code failed{p_end}
{synopt:{cmd:r(noresult)}}runs with no result{p_end}

{p2col 5 20 24 2: Macros}{p_end}
{synopt:{cmd:r(missedlist)}}numbers of the missed faults{p_end}
{synopt:{cmd:r(file)}}({cmd:code}) the file faults were planted in{p_end}
{synopt:{cmd:r(tests)}}({cmd:code}) the tests file, when given{p_end}
{synopt:{cmd:r(checks)}}({cmd:data}) the checks file{p_end}
{synopt:{cmd:r(data)}}({cmd:data}) the data file, when given{p_end}
{synopt:{cmd:r(stata)}}the Stata executable the runs used{p_end}
{synopt:{cmd:r(work)}}the work folder, with {cmd:keep}{p_end}
{p2colreset}{...}

{pstd}With {cmd:list}, only {cmd:r(N)} and the file names are stored.{p_end}


{marker references}{...}
{title:References}

{phang}DeMillo, R. A., R. J. Lipton, and F. G. Sayward.  1978.  Hints on test
data selection: Help for the practicing programmer.  {it:Computer} 11(4):
34-41.  {browse "https://doi.org/10.1109/C-M.1978.218136":doi:10.1109/C-M.1978.218136}{p_end}


{title:Companion book}

{pstd}
{cmd:tripcheck} is used in Chapters 13 and 15 of:{p_end}

{phang}
Booth, E. A., and E. Teas.  January 2027.
{it:Applied Program Evaluation Using Stata: A Practical Workflow from Data to}
{it:Deliverables}.  Austin, TX: Applied Evidence Press.
{browse "https://ericabooth.github.io/applied-evaluation-stata/"}{p_end}


{marker author}{...}
{title:Author}

{pstd}
Eric A. Booth, Sr Researcher, Texas 2036{break}
Support: eric.a.booth@gmail.com{break}
MIT-licensed.  Issues and suggestions at the
{browse "https://github.com/ericabooth/tripcheck-stata-public":GitHub repository}.{p_end}
