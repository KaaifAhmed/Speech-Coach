# SDLC

## Phase-by-Phase

### Phase 1 — Discovery & SRS Generation
**Typical duration: 30–60 min**

Complete the general project discovery with the project team. Use the answers to generate an SRS-style document containing the problem statement, scope, user stories, and prioritized requirements.

**Output:** `srs.md`

### Phase 2 — Solution Design
**Typical duration: 30–60 min**

Map the requirements onto the selected architecture. Define the responsibilities of each service or module, the data and API boundaries between them, and the role of any AI components. End with a component structure and clear ownership assignments.

**Output:** Updated `architecture.md`, ownership assignments

### Phase 3 — Component Design
**Typical duration: 30–60 min**

Each owner defines their component contract, including endpoints, request and response shapes, data models, and key logic. This design pass creates explicit interfaces so components can be implemented independently.

**Output:** One filled contract per component

### Phase 4 — Implementation
**Typical duration: Project-dependent**

Implement each component according to its locked contract and the project coding guidelines. Owners review implementation output and resolve defects before integration.

**Output:** Working code per component, committed to the repository

### Phase 5 — Component (Unit) Testing
**Typical duration: Project-dependent**

Each owner writes and runs unit tests for their component according to the testing guidelines. A component is not complete until its tests pass.

**Output:** Passing test suite per component

### Phase 6 — Integration & System Testing
**Typical duration: Project-dependent**

Combine all components and replace mocks with real inter-service calls. Start the full stack, run end-to-end tests, and verify behavior through the user-facing entry point. Resolve contract mismatches at the integration layer without rewriting independent components.

**Output:** Full system running end-to-end locally

### Phase 7 — Refinement
**Typical duration: Project-dependent**

Fix issues surfaced by integration and system testing. Avoid new features during refinement so the focus remains on stability and correctness.

**Output:** Stable, deployable build

### Phase 8 — Documentation
**Typical duration: Project-dependent**

Document the implemented solution, architecture, setup process, usage, key decisions, and operational requirements. Keep the documentation concise and complete.

**Output:** Final `README.md`, project documentation, and deployable build

### Phase 9 — Presentation
**Typical duration: Project-dependent**

Prepare a clear presentation of the problem, solution, architecture, implementation, testing, and outcomes. Reuse the completed documentation to keep the material accurate and consistent.

**Output:** Project presentation and summary

## Standard Phase Sequence

| Order | Phase | Purpose |
|---|---|---|
| 1 | Discovery & SRS | Establish the problem and requirements |
| 2 | Solution Design | Define architecture and responsibilities |
| 3 | Component Design | Define implementation contracts |
| 4 | Implementation | Build the components |
| 5 | Component Testing | Validate individual components |
| 6 | Integration & System Testing | Validate the complete system |
| 7 | Refinement | Stabilize the build |
| 8 | Documentation | Record the completed solution |
| 9 | Presentation | Communicate the outcomes |
