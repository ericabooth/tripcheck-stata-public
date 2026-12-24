# tripcheck

Plant one fault at a time and see whether your checks catch it, for Stata 16.0+.

An `assert` line, a test battery, or a set of data checks protects you only
if it stops the run when something is wrong. `tripcheck` tests that. It
plants one fault at a time, in your code or in your data, runs your checks
in a new batch session of Stata, and reports which faults the checks caught
and which they missed. For each missed fault, you can add a check that would
stop the run.

- **`tripcheck code`** plants faults in a do-file that contains its own
  `assert` lines, or in an ado-file and the do-file that tests it. A fault
  changes one piece of text: a `<` becomes `<=`, a line goes missing, a
  denominator drops out of a formula.
- **`tripcheck data`** plants defects in a dataset and runs a do-file of
  checks on each faulty copy: a duplicate record, a missing value, a value
  far too large, a number stored as text, a dropped variable.

Faults come from a plain-text file you write, from rules `tripcheck`
applies itself (`auto`), or both. You can ask an AI assistant to draft
faults that look like real mistakes; review its list, then run `tripcheck` to
see which ones your checks catch. `tripcheck` never changes your files. It
plants every fault in a copy in a temporary folder.

Before it plants anything, `tripcheck` runs your checks on the clean file or
data, which must pass, and once with the code disabled (or every variable
dropped), which must fail. This control run shows that the checks use the
copy that `tripcheck` plants faults in.

## Install

```stata
net install tripcheck, from("https://raw.githubusercontent.com/ericabooth/tripcheck-stata-public/main/") replace
help tripcheck
```

The four example files below come with the package. `net get` copies them
to the working directory:

```stata
net get tripcheck, from("https://raw.githubusercontent.com/ericabooth/tripcheck-stata-public/main/") replace
```

## Quick start

```stata
* a pipeline step with its own tripwires, and three faults to plant in it
type tripcheck_step.do
type tripcheck_faults.txt
tripcheck code using tripcheck_step.do, faults(tripcheck_faults.txt)

* add the faults tripcheck writes itself; list them before running them
tripcheck code using tripcheck_step.do, auto list
tripcheck code using tripcheck_step.do, faults(tripcheck_faults.txt) auto

* checks on input data, with defects planted in the data in memory
sysuse nlsw88, clear
type tripcheck_checks.do
tripcheck data using tripcheck_checks.do, auto vars(wage)
tripcheck data using tripcheck_checks.do, faults(tripcheck_defects.txt)
```

The first `tripcheck code` call prints:

```
tripcheck code: tripcheck_step.do
Clean run: the checks pass. Planting 3 faults, one at a time.

    #  Line  Result     Stopped  Fault
  ---  ----  ---------  -------  ----------------------
    1     3  caught     r(9)     the low-pay line moves to $6
    2     7  caught     r(9)     a missing tenure counts as long tenure
    3     7  caught     r(9)     long tenure leaves out exactly 10 years

Caught 3 of 3 faults.
```

For an ado-file, name the do-file that tests it:

```stata
tripcheck code using mycommand.ado, tests(test_mycommand.do) auto saving(trips, replace)
```

## The faults file

Each faults file contains one kind of fault: code faults for `tripcheck code`,
or data defects for `tripcheck data`. A code fault gives text to find (exactly
once) and what to put in its place:

```
fault  the low-pay line moves to $6
change wage < 5
to     wage < 6
```

A data defect gives the Stata code that plants it:

```
fault  a wage recorded in cents
run    replace wage = wage * 100 in 1
```

An empty `to` line removes the text. Lines that start with `*` or `//` are
comments.

## Syntax

```stata
tripcheck code using filename, [faults(faultsfile)] [auto]
    [tests(testsfile) only(numlist) list saving(filename[, replace])
     stata(path) timelimit(#) keep]

tripcheck data using checksfile, [faults(faultsfile)] [auto]
    [data(filename) vars(varlist) only(numlist) list saving(filename[, replace])
     stata(path) timelimit(#) keep]
```

- `faults()`: a text file of faults or defects; `auto`: add the ones
  `tripcheck` writes itself. Give one or both.
- `tests()`: the do-file that tests an ado-file (required for an ado-file).
  It must call the command by name; `tripcheck` stops with an error if the
  tests load it from another folder.
- `data()`: a `.dta` file to plant defects in; default is the data in memory,
  which are unchanged when the command ends.
- `vars()`: limit the `auto` defects to these variables.
- `only()`: run these faults, numbered as `list` shows them.
- `list`: list the faults and run nothing.
- `saving()`: one row per fault with its text, result, return code, and
  message.
- `stata()`: the Stata executable for the batch runs; found automatically
  when omitted.
- `timelimit(#)`: seconds a run may take (the default, `timelimit(0)`, is ten
  times the clean run, at least 60; the clean and control runs have no
  limit); a fault that makes a loop run forever is stopped and
  reported as `no result`. Uses `perl` on macOS and Linux.
- `keep`: keep the work folder with a log of every run.

## What the output shows

One row per fault: `caught` (the checks stopped the run, with the return
code they stopped with), `missed` (the checks passed with the fault in
place), `error` (the code that plants a data defect failed; `saving()` stores this
result as `not planted`), or `no result` (the run hit the time limit). The
summary lists each missed fault with the text before and after the change.
Missed faults do not stop `tripcheck`; to make a pipeline stop on a missed
fault, add `assert r(missed) == 0` after the command.

Each missed fault needs a decision. A `<` that becomes `<=` changes
nothing when no value in the data equals the boundary, so no check on those
data can catch it. Decide whether the fault matters; if it does, add a check
(often a test case with a value on the boundary) and rerun with `only()`.

## Stored results

| Result | Contents |
| --- | --- |
| `r(N)` | faults run (or listed) |
| `r(caught)`, `r(missed)`, `r(noresult)` | counts by result |
| `r(notplanted)` | (`data`) defects whose code failed |
| `r(missedlist)` | numbers of the missed faults |
| `r(file)`, `r(tests)` | (`code`) the file and the tests |
| `r(checks)`, `r(data)` | (`data`) the checks file and the data file |
| `r(stata)` | the Stata executable the runs used |
| `r(work)` | the work folder, with `keep` |

## Testing

`test_tripcheck.do` runs the command on the fixtures in `tests/` (a small
ado-file and its tests, a loop that a fault makes endless) and on the
example files, and checks every count, the saved results, the error codes,
the time limit, and that the original files and the data in memory are
unchanged. Run it in batch from any scratch directory, with the package folder
in the path and as the argument
(`stata-mp -b do "<package folder>/test_tripcheck.do" "<package folder>"`).
Stata names the batch log after the last argument, so read
`<package folder>.log` (for a clone, `tripcheck-stata-public.log`); it ends
with `ALL TRIPCHECK TESTS PASSED`. The battery starts several dozen batch
runs of Stata and takes under a minute. Tested on macOS with Stata 16.1 and
StataNow 19.5, each with `varabbrev` on and off.
The Windows code path (`StataMP-64.exe /e`) has not been tested.

## Changelog

- 0.1.1 (2026-12-09): a message about one defect that could not be planted,
  or one run with no result, now uses the singular. Help and README
  corrections: the control run is named, the error codes and time limits are
  documented, and the `rateshrink` example copies its files from GitHub.
- 0.1.0 (2026-12-09): first release.

## Companion book

`tripcheck` is used in Chapters 13 and 15 of:

Booth, E. A., and E. Teas. January 2027. *Applied Program Evaluation Using Stata:
A Practical Workflow from Data to Deliverables*. Austin, TX: Applied Evidence Press.
<https://ericabooth.github.io/applied-evaluation-stata/>

## Author and license

Eric A. Booth, Sr Researcher, Texas 2036 (eric.a.booth@gmail.com).

MIT. Copyright (c) 2026 Eric A. Booth. See `LICENSE`.
