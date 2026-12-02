# G2 architecture and transaction contract

**APPROVED at G2, 1 December 2026.** The endpoint defers externally visible effects to APB completion. Reopen G2 if an independent consumer requires earlier visibility.

## Interface and effect boundary

One APB4 Completer, one synchronous register endpoint and one outstanding transfer. Inputs are `PCLK`, active-low `PRESETn`, `PSEL`, `PENABLE`, `PWRITE`, `PADDR[31:0]`, `PWDATA[31:0]`, `PSTRB[3:0]` and `PPROT[2:0]`. Outputs are `PREADY`, `PSLVERR` and `PRDATA[31:0]`. Addresses are byte offsets local to this endpoint. The Completer accepts all PPROT values with identical behavior. Upstream components own access control. Clock and reset are shared with the requester. At the logical interface, sample all input transfers on the rising edge of PCLK. [Arm IHI 0024E §§2.1, 3.1–3.5, 4.1 and Appendix A, accessed 1 December 2026](https://documentation-service.arm.com/static/63fe2c1356ea36189d4e79f3)

- Setup is `PSEL && !PENABLE`. The selected Access phase follows Setup. The compliant requester holds its address, direction, select and protection fields through completion, and holds write data in active lanes and write strobes for writes. During a stalled selected Access, it holds PENABLE high. Read strobes are zero. PENABLE can toggle for other Completers when PSEL is low.
- The candidate can decode the live Access inputs. The stability contract provides the original request fields while the transfer waits. When a variant captures a request field internally, the use of that copy is subject to the same integrity and fault coverage requirements as other sequential state.
- A completion is a sampled rising edge with `PRESETn && PSEL && PENABLE && PREADY`. A successful completion additionally requires `!PSLVERR`. Only a successful legal write updates the architectural write state, on that same edge. Read data at successful completion represents the trusted logical value immediately before that edge. Drive PRDATA to zero for writes, errors and non-completing cycles. Drive PREADY low outside selected Access and PSLVERR low outside completion.
- Every selected Setup defines a fresh transfer. Two identical adjacent requests each have their own completion. APB's Setup/Access lifetime and synchronous retirement at completion provide transaction identity. The default candidate has no hardware transaction ID, replay queue or response cache.
- Reset takes priority over any completion and restores all state, including code bits and diagnostic state. Suppress PREADY and PSLVERR during reset. The logical reset is synchronous to PCLK, with PRESETn asserted across at least one rising edge. The requester starts with a fresh Setup after release. Any pending transfer is aborted by reset. Pad-level reset conditioning is **OPEN**.

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> Setup: Selected setup
    Setup --> Access: Next selected access
    Access --> Access: PREADY low
    Access --> Idle: Completion, no next setup
    Access --> Setup: Completion, then selected setup
    Access --> Idle: Reset aborts
    Setup --> Idle: Reset aborts
```

The diagram describes bus phases. A variant may derive them directly from the requester. A wait state never authorizes an effect.

## Register map

| Offset | Register | Reset | Read | Write |
|---|---|---|---|---|
| `0x00` | Scratch | 0 | Return current scratch value | Merge byte lane n when `PSTRB[n]` is high. A zero mask succeeds with no change. |
| `0x04` | Event count | 0 | Return current count | `PSTRB=1111` increments once modulo 2³². PWDATA is ignored. Other masks return an error. |
| `0x08` | Diagnostic status | 0 | Bit 0 is sticky repair-seen. Other bits read zero. | Error. |
| `0x0C` | Repair count | 0 | Return saturating 32-bit repair count | Error. |

All other offsets, including a misaligned offset, complete with PSLVERR and leave scratch and event count unchanged. Reads have no side effects. Diagnostic state can update on an independent repair, including during idle or an error transfer. Valid operations must still succeed under the modeled upset. A deliberate fault-induced PSLVERR or loss of a valid operation fails that requirement. The logical repair count increments once when a detected corrupt representation is repaired, even when the corrupt representation belongs to the repair counter. Implement this as one update from the trusted decoded prior diagnostic state. Compare functional traffic and fault diagnostics separately.

## Fault episode and recovery

- Start in a reset-reachable valid state. In one episode, select any implemented sequential bit and one cycle between rising edges. Apply XOR to its stored value immediately after the previous edge's normal update. The subsequent combinational read observes the flipped stored bit, and the changed value persists until rewritten. Cover injection before the completing edge via its preceding state and after completion via its resulting state. Include the first cycle after reset release, idle, Setup, Access waits and back-to-back transfers.
- Include all sequential bits within the endpoint boundary. Inventory data, diagnostic state, state encoding, retained request and response state when present, validity, correction and recovery control, counters, code bits and redundant replicas. Enumerate physical bit indices at G3/G4 from actual RTL and audit the synthesized mapping. The logical stored data is 32 scratch bits, 32 event-count bits, 32 repair-count bits and one sticky bit. The [G4 fault-site inventory](../results/g4/README.md#fault-site-indices) records the implemented widths and extra state. Use an always-live check or another bounded scrub mechanism for idle storage.
- Exclusions are the upstream requester, external bus pin corruption, clock and reset faults, combinational transients and multi-bit or overlapping upsets. The one-episode proof may forbid a second fault until complete repair. A claim for repeated separated events requires showing repair restores the valid representation and refinement invariant, including the ability to admit another episode without a reset. Reset may interrupt an episode and must reestablish its initial invariant.
- The approved bounds are at most eight rising edges from the first selected Access sample to completion, counting that sample as edge one, and at most eight rising edges after an upset to restore the protected representation, including idle. Progress is required while reset remains released. The owned endpoint has no independent ready input. The proof uses requester wait-state compliance and does not assume internal readiness, eventual repair or the correctness of any stored state.
- Correct or recover all logical values used at completion. An integrity mismatch can stall a completion while recovery proceeds. At a repair edge that also completes an operation, write the code for the **new trusted logical state**, rather than repairing by overwriting an authorized effect with its old value. After a committed write, recovery can correct storage but cannot cause another logical increment or substitute a fresh APB transaction. Detection-only designs are separate weaker baselines unless they demonstrate the same success guarantee.

## Matched comparison and freeze review

Use the same mapped address and strobe behavior, endpoint state, diagnostic outputs and completion semantics across variants. The unprotected reference implements normal operations and initializes diagnostics. The corrected-state baseline protects all effect-bearing and auxiliary state with single-bit correction. The TMR baseline uses majority voting and repair feedback over comparable state and reports which state and shared logic are present. The candidate exploits APB request stability and the atomic completion edge to avoid retaining fields where feasible and uses targeted correction for remaining state. Evaluate area against **both** protected comparators. If the direct corrected-state comparator already uses the same minimal state at equivalent cost, report the result and reconsider the proposed contribution. Observe cycle counts separately from the transaction-ordered functional comparison.

Pad I/O, physical fault coverage and implementation choices remain open. The [property plan](03-verification.md) and [requirements CSV](../formal/requirements.csv) track evidence against this contract.
