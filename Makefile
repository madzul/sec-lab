.PHONY: help recon web greenbone nessus scan all down reset status targets check
help:      ; @./lab
recon:     ; ./lab up recon
web:       ; ./lab up web
greenbone: ; ./lab up greenbone
nessus:    ; ./lab up nessus
scan:      ; ./lab up scan
all:       ; ./lab up all
down:      ; ./lab down
reset:     ; ./lab reset
status:    ; ./lab status
targets:   ; ./lab targets
check:     ; ./lab check
