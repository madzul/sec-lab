.PHONY: up down reset status logs baseline-juice baseline-dvwa full-juice
up:             ; ./scripts/lab.sh up
down:           ; ./scripts/lab.sh down
reset:          ; ./scripts/lab.sh reset
status:         ; ./scripts/lab.sh status
logs:           ; ./scripts/lab.sh logs
baseline-juice: ; ./scripts/lab.sh baseline juice
baseline-dvwa:  ; ./scripts/lab.sh baseline dvwa
full-juice:     ; ./scripts/lab.sh fullscan juice
