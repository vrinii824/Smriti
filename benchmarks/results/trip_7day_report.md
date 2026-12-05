# 7-Day Goa & Hampi Trip — Day-by-Day Simulation Report (SYNTHETIC)

> Demonstrates incremental 1-day-at-a-time ingestion, real-time contradiction detection, EXIF skew alignment, separate AI-INFERRED gap reasoning, and offline Ask responses.

| Step | Signals | Events | Inferred | Conflicts | EXIF Fixes | Latency | New Situation Reacted To |
|---|---:|---:|---:|---:|---:|---:|---|
| **Day 1 · Goa Arrival & Flight Delay** | 7 | 4 | 1 | 1 | 1 | 66.66 ms | Flight timeShift + EXIF skew + Airport→Resort travel inferred |
| **Day 2 · Chapora Fort & Cancelled Scuba** | 13 | 7 | 1 | 2 | 2 | 2.42 ms | Scuba cancelled (Claimed > Planned) + Chapora voice note |
| **Day 3 · Old Goa & Corrupted GPS Glitch** | 19 | 10 | 3 | 3 | 2 | 4.49 ms | Delhi GPS glitch rejected (impossibleLocation) + Panjim travel |
| **Day 4 · Dudhsagar Trek (Missing Breakfast)** | 24 | 11 | 3 | 3 | 2 | 5.32 ms | Dudhsagar 5-signal corroboration (>98% confidence) |
| **Day 5 · Highway Drive to Hampi & Sunset** | 30 | 14 | 3 | 4 | 2 | 2.44 ms | NH748 highway trip + Matanga Hill sunset |
| **Day 6 · Hampi Temples & Coracle Time Shift** | 37 | 17 | 4 | 5 | 2 | 5.63 ms | Vittala travel inferred + Coracle timeShift |
| **Day 7 · Return via Hubli Airport** | 41 | 19 | 5 | 5 | 2 | 2.68 ms | Hampi→Hubli Airport travel inferred (full 7-day graph) |

## Real-Time Ask Reactions (After Each Day Is Added)

### Day 1 Query: *"What happened to my Goa flight?"*
- **Engine interpretation:** Matched keywords [goa, flight] → "Flight to Goa (GOX)" (11:30). Showing ±90 min around it.
- **Returned timeline items (4):**
  - `DIRECT EVIDENCE` **Activity (1 items)** (51%)
  - `DIRECT EVIDENCE` **Flight to Goa (GOX)** (94%)
  - `AI-INFERRED` **Travel: Goa Airport → Baga Beach Resort** (60%)
  - `DIRECT EVIDENCE` **At Baga Beach Resort** (98%)

### Day 2 Query: *"Was scuba diving cancelled?"*
- **Engine interpretation:** Matched keywords [scuba, diving, cancelled] → "Scuba Diving at Grande Island" (11:00). Showing ±90 min around it.
- **Returned timeline items (1):**
  - `DIRECT EVIDENCE` **Scuba Diving at Grande Island** (7%, CANCELLED)

### Day 3 Query: *"What happened at Basilica of Bom Jesus?"*
- **Engine interpretation:** Matched keywords [basilica, bom, jesu] → "At Basilica of Bom Jesus" (11:00). Showing ±90 min around it.
- **Returned timeline items (4):**
  - `AI-INFERRED` **Travel: Baga Beach Resort → Basilica of Bom Jesus** (42%)
  - `DIRECT EVIDENCE` **At Basilica of Bom Jesus** (98%)
  - `AI-INFERRED` **Travel: Basilica of Bom Jesus → Panjim Latin Quarter** (60%)
  - `DIRECT EVIDENCE` **At Panjim Latin Quarter** (98%)

### Day 4 Query: *"Tell me about Dudhsagar Falls"*
- **Engine interpretation:** Matched keywords [dudhsagar, fall] → "At Dudhsagar Falls" (11:00). Showing ±90 min around it.
- **Returned timeline items (1):**
  - `DIRECT EVIDENCE` **At Dudhsagar Falls** (100%)

### Day 5 Query: *"Where was the best sunset?"*
- **Engine interpretation:** Matched keywords [best, sunset] → "At Matanga Hill" (17:20). Showing ±90 min around it.
- **Returned timeline items (1):**
  - `DIRECT EVIDENCE` **At Matanga Hill** (99%)

### Day 6 Query: *"Where did I see the stone chariot?"*
- **Engine interpretation:** Matched keywords [see, stone, chariot] → "At Vittala Temple" (11:00). Showing ±90 min around it.
- **Returned timeline items (3):**
  - `DIRECT EVIDENCE` **At Virupaksha Temple** (85%)
  - `AI-INFERRED` **Travel: Virupaksha Temple → Vittala Temple** (60%)
  - `DIRECT EVIDENCE` **At Vittala Temple** (98%)

### Day 7 Query: *"Where was my return flight?"*
- **Engine interpretation:** Matched keywords [return, flight] → "At Hubli Airport" (11:40). Showing ±90 min around it.
- **Returned timeline items (2):**
  - `AI-INFERRED` **Travel: Hampi Heritage Resort → Hubli Airport** (42%)
  - `DIRECT EVIDENCE` **At Hubli Airport** (99%)

