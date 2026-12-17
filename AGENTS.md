# EmbeddedAudioIP engineering workflow

Use this independent checkout for the IP. Confirm the Git root, `VERSION`, the actual `fpga-flow --version` and the local overrides before planning work. Keep run products in `build/`. Public catalog entries belong to the FPGAFlow maintainers. Never copy this repository into the tool or populate its catalog from a user's project.

## Design and review

- Start with `fpga-project.toml`, `flow/design.toml`, `contracts/` and the product guide. Use `fpga-flow ip review cdc`, `fpga-flow ip acceptance plan` and `fpga-flow ip delivery plan` to check the intended scope.
- Match the selected clock source to the board. The catalog defaults to an external clock and the RTL defaults to two PLLs. For other rates or slots, recalculate BCLK, the XDC divider, queue budgets and the design contract.
- Verify each mailbox request, payload hold, acknowledgement and two-sided reset. Preserve the monitor's pre-gain sample identity and distinguish serializer consumption from AXI acceptance. Check setup, hold, pulse width, CDC, all three bus skew groups and I/O delays against routed reports after integration changes.
- Keep register offsets synchronized across JSON, C, RTL and both manuals. For new behavior add tests covering expected operation and an observable failure. Keep both editable diagrams and their SVGs synchronized.

## Evidence and delivery

1. Run `fpga-flow validate --suite host` and `fpga-flow ip docs review`. Build `product_guides` with dependencies and review both PDFs at reading size. The manuals ship alongside the hardware and driver ZIPs.
2. For behavioral changes run `fpga-flow validate --suite sim`. This includes XSim, C driver tests and a bounded FIFO check. Review the affected test logs. Use `docs/validation.md` for separate board measurements. Distinguish previous implementation data from current evidence.
3. Review `release-plan` before `release-run`. Verify the local delivery with `ip delivery verify` and check `ip acceptance audit`. Do not replace public archives or repin their digests as part of a local delivery.
4. After fixing and validating a problem, search existing knowledge entries. Record the reusable mechanism, prerequisites, test and limitations without project identity. Review any new `knowledge contribute` entry before applying it locally. Record the knowledge ID or explain why the information remains project-specific.
