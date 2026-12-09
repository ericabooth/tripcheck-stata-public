* tripcheck_step.do: an example pipeline step with its own tripwires
sysuse nlsw88, clear
generate byte lowpay = wage < 5
assert !missing(lowpay)
count if lowpay
assert r(N) == 757
generate byte longtenure = tenure >= 10 if !missing(tenure)
count if longtenure == 1
assert r(N) == 495
display "STEP PASSED"
