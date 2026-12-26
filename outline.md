# Petri Nets as a Universal Abstraction
## A Practitioner's Guide to Modeling with pflow

This is the master table of contents. `genindex.py` generates it from `chapters/SUMMARY.md`, each chapter's `**Learning objective**:` line and its second-level headings, and the build's test fails when it departs from a chapter's objective. Chapter numbers are the positions in `SUMMARY.md` and match the file names; `REFOCUS-2026-12.md` says what changed in the December 2026 refocus and why.

---

## Front matter

### Preface

**Learning objective**: what the book is for (models you can check and music you can play, on one foundation), two readers with a reading track each, the five ideas under both, and what the book claims and does not

Sections:
- Who This Book Is For
- How to Read This Book
- The Foundation Under Both
- What This Book Claims, and What It Does Not
- The Ecosystem
- Conventions
- Acknowledgments
- License

---

## Part I: Foundations

### Chapter 1: A Model You Can Check

**Learning objective**: Read a net as places, transitions, arcs and tokens, fire a traffic light by hand, and see how far a check reaches: consistent and re-runnable, not correct.

Sections:
- The Problem with Informal Models
- A Brief History
- Places, Transitions, Arcs, Tokens
- Your First Net: A Traffic Stoplight
- Small Models, and Who Writes Them

### Chapter 2: The Mathematics of Flow

**Learning objective**: Read and write the formal notation: firing rules, the incidence matrix and its input/output pair, the state equation and invariants.

Sections:
- The Formal Definition
- Markings and the State Vector
- Firing Rules and Reachability
- The Incidence Matrix
- P-Invariants and Conservation Laws
- What the Matrix Decides, and What It Does Not

### Chapter 3: From Discrete to Continuous

**Learning objective**: Convert a net into an ODE system, and learn which constructs the continuous reading cannot express.

Sections:
- Why Discrete Event Simulation Hits Walls
- Mass-Action Kinetics
- The Continuous Relaxation
- Numerical Integration
- Equilibrium Detection
- When the Relaxation Doesn't Apply

### Chapter 4: The Token Language

**Learning objective**: Write a model as text that compiles to a net, with guards, invariants and typed state, and compose typed nets by links.

Sections:
- The Four Primitives
- S-Expression Syntax
- Guards and Conditional Firing
- Weighted Arcs and Inhibitor Arcs
- Tokens vs. Data
- Net Types and Typed Links
- The Execution Pipeline
- Which Notation When

---

## Part II: Applications

### Chapter 5: Resource Modeling — The Coffee Shop

**Learning objective**: Model inventory as token flow, read the depletion order from recipe arithmetic and an ODE run, and see why a conservation law still holds when the run fails.

Sections:
- The Problem
- Defining the Net
- Weighted Arcs as Recipes
- ODE Simulation for Capacity Planning
- Bottleneck Analysis from Equilibrium
- Restocking and Capacity Limits
- Full Day Simulation
- From Model to Application

### Chapter 6: Game Mechanics — Tic-Tac-Toe

**Learning objective**: Encode board, turn and win rules as token flow, score moves by ODE simulation with no game heuristics, and see where that needs an exact search behind it.

Sections:
- The Board as Places
- Turn Control: A Constraint and a Check
- History Places for Pattern Detection
- Win Detection Without Search
- ODE-Guided Strategy
- Game Halting and Draw Detection
- The Integer Reduction
- Exact Search over the Declared Net
- Declaring the Opponent
- What Carries to Other Games

### Chapter 7: Constraint Satisfaction — Sudoku

**Learning objective**: Write a puzzle's rules as arcs so that a rule-breaking move cannot fire, and see why a collector wired as one conjunction never fires.

Sections:
- The Puzzle
- Rules as Arcs
- The Same Rules as Collectors
- Scaling from 4×4 to 9×9
- What Carries Over

### Chapter 8: Optimization — The Knapsack Problem

**Learning objective**: See why a continuous relaxation of a knapsack net cannot read item values, and what a one-at-a-time exclusion pass, a technique that works on any net, adds.

Sections:
- The 0/1 Knapsack as a Petri Net
- Why Every Item Is Taken Equally
- Continuous Relaxation and Rounding
- Exclusion Analysis for Sensitivity
- Comparison with Branch-and-Bound

### Chapter 9: Biochemistry — Enzyme Kinetics

**Learning objective**: See a reaction written as places and transitions give its rate equations and two conservation laws with no one typing them, and where Michaelis-Menten enters.

Sections:
- Substrate, Enzyme, Product
- The Petri Net
- Mass-Action Kinetics as Native Semantics
- Michaelis-Menten as an Approximation
- Conservation Laws from P-Invariants
- Parameter Exploration and Sensitivity
- Beyond Chemistry

### Chapter 10: Complex State Machines — Texas Hold'em

**Learning objective**: Read what a five-seat, four-street process holds in its arcs, phase order and turn order, and where the structure stops: guards, chips and roles.

Sections:
- The Challenge
- Phase Places
- Turn Tokens
- Betting Conditions as Guard Expressions
- The Model Structure
- Event Sourcing for Audit Trails
- Hand Strength Lives Outside the Net
- Compositional Design

---

## Part III: A Net, Read Other Ways

### Chapter 11: Process Mining

**Learning objective**: Recover an executable model from an event log, measure how far the log and the model agree, and read the model as a language that the log only samples.

Sections:
- Event Logs: The Raw Material
- Process Discovery
- Timing Analysis and Rate Learning
- Predictive Monitoring
- What the Hospital Case Does and Does Not Show
- Conformance Checking
- Generator and Recognizer: Net and Language

### Chapter 12: A Firing, Proved — Zero-Knowledge Proofs

**Learning objective**: Turn one firing of a net into a statement a third party can check without seeing the marking, and say what it leaves visible and does not establish.

Sections:
- The Statement Being Proven
- State Commitment via MiMC Hashing
- The Circuit in Five Steps
- Topology as Circuit Constants
- Groth16 Proofs
- ZK Tic-Tac-Toe: A Complete Example
- Beyond Games: Token Transfers
- What ZK Doesn't Hide
- Generating the Circuit

### Chapter 13: Rates from Topology, and What Belongs in the Marking

**Learning objective**: Read a net's wiring as a graph to derive rate constants and rankings, and decide whether a number belongs in the net's marking or outside it.

Sections:
- From Graph Connectivity to Rate Constants
- What Belongs in the Marking

### Chapter 14: On-Chain Verification

**Learning objective**: Read how guards, invariants and a Merkle tree become ZK constraints and what a contract compares on-chain, see where the generated code does not build, and find the contract path that is checked against shared vectors.

Sections:
- Guard Compilation
- Merkle State Commitment
- State Invariants in Circuits
- What the Chain Checks
- The Contract Path That Is Checked
- ZK Hold'em: Topology-Derived Payouts
- Two Games, Two Sources of Value

---

## Part IV: Models as Values

### Chapter 15: Identity — What a Content ID Names

**Learning objective**: Say what a content ID commits to for a model and for a program, recompute one yourself, and know where the name stops.

Sections:
- What a Content ID Names
- What a Model's Name Is Meant to Name
- How pflow Seals a Model
- How BeatScript Names a Program
- What the Name Does Not Promise
- What Holds the Implementations Together

### Chapter 16: Declarative Infrastructure

**Learning objective**: Read a model file as one declared document that the editor, solver, renderer and seal derive from, and see why a context that only grows keeps old models valid.

Sections:
- A Model Is a Declared Document
- Purely Declarative
- Monotonic Expansion
- Identity Is Read From the Document
- What @context Does
- Practical Implications

---

## Part V: Building with pflow

### Chapter 17: The Visual Editor — pflow.xyz

**Learning objective**: Draw a net, or describe a system and have an assistant build it, then export it as JSON-LD and iterate on it in the browser.

Sections:
- The Editor Interface
- Describing Instead of Drawing
- Drawing Nets: Click-to-Place Workflow
- From Visual to Formal
- In-Browser Simulation
- Export Formats
- Sharing and Embedding Models
- The Editor as a Design Tool

### Chapter 18: From Description to Checked Model

**Learning objective**: Turn a plain-language description into a model that an engine checks and anyone can re-run, and say which claims are checked and which are only judged.

Sections:
- From a Sentence to a Net
- What the Engine Decides
- One Sentence, Two Nets
- What Stays with the Reader
- Refusing Rather Than Guessing
- Seeded Runs, Re-Run by Anyone
- The Same Stance in a Smaller Language
- What the Retired Service Did

### Chapter 19: The go-pflow Library

**Learning objective**: Know what the engine behind pflow.xyz computes and refuses to compute, how separately written nets compose, and how far its higher-level packages reach.

Sections:
- Package Overview
- Two Shapes, One Converter
- Building Nets
- Running Simulations
- Reading Results
- Reachability Analysis
- What the Engine Refuses
- What a Verdict Reaches
- Composing Nets
- Higher-Level Abstractions
- The Rest of the Tour
- Which Type Each Package Reads

### Chapter 20: Dual Implementation and Verification

**Learning objective**: Say what agreement between independent implementations of one specification checks, and where it stops.

Sections:
- Why Two Implementations?
- What the Parity Tests Compare
- The Tsit5 Algorithm — Twice
- Event Sourcing
- The Verification Loop
- Token Model Equivalence
- What Parity Proves
- From Two to Thirty-Nine
- The Ecosystem View
- Three Witnesses and a Fourth

---

## Part VI: A Second Language on the Same Nets

### Chapter 21: BeatScript — A Language on the Same Nets

**Learning objective**: Read a BeatScript program as text and as the nets it compiles to, and say what is built, what is only designed, and where a content ID stops.

Sections:
- What bitwrap and BeatScript Are For
- A First Beat
- From Text to Nets
- Text and Net: Two Faces of One Object
- Same Song, Different Text
- The Laws the Canonical Form Keeps
- Nets All the Way Down
- A Small Language Above the Nets
- What Is Built and What Is Designed

### Chapter 22: One Grammar, Many Views — The Syntax Graph and Its Cut

**Learning objective**: Read a grammar as a graph, say what a person decides in a block editor and what the grammar supplies, and tell a structural constraint from a skippable check.

Sections:
- The Grammar as a Graph
- The Cut
- What Fits Where
- A View of the Text, Not a Second Language
- Why the Cut Is Structural
- Three Typed Gluings
- What Is Built and What Is Not

---

## Part VII: The Factory

### Chapter 23: The Factory — Declare, Derive, Recover

**Learning objective**: Apply the book's line between structure and skippable checks to the process that builds the software, and see which parts of that account a reader can verify.

Sections:
- What the Factory Is For
- A Description, Not a Receipt
- Order as Data
- A Decision That Is a Function
- Judgment Behind Structure
- Recovery
- Where the Factory Is a Net
- Where the Gates Stop
- What Would Change If It Were Public

---

## Part VIII: What Is Proved

### Chapter 24: Past, Present, Future — One Equality per Tense

**Learning objective**: Tell apart the three ways two running models can be the same (same runs so far, same net up to renaming, same behaviour from here on), name the theorem behind each and its hypotheses, and say what a trace comparison between two implementations can and cannot establish.

Sections:
- Tropical Past, Predicate Future
- The Past: Same Runs
- The Present: Same Net, Renamed
- The Future: Same Behaviour
- Iso, Then Bisimilarity, Then Traces
- The Zipper: Where the Present Sits
- Grades: What the Past Cost
- Quantities, Briefly
- The Future Under Composition
- The Spec and the Backend
- Where It Stops

---

## Epilogue

### Chapter 25: What the Abstraction Sits On

**Learning objective**: Say what pflow and BeatScript stand on in common (structure that cannot be otherwise, a text and a net, a computed name) and how far each check of it reaches.

Sections:
- Two Products on One Foundation
- Structure and Check
- Text and Net
- Symmetry Made Canonical
- One Grammar, Many Views
- Where the Same Primitives Already Run
- Agreement, and Where It Stops
- What the Small Nets Held
- A Model Is a Value
- What Is Still Open

---

## Appendices

### Appendix A: Solver Parameter Reference

**Learning objective**: solver methods, tolerances and presets in go-pflow, and how adaptive stepping fails quietly

Sections:
- Solver Methods
- Configuration Parameters
- Option Presets
- Equilibrium Detection
- When to Use Which Solver

### Appendix B: Token Language Grammar

**Learning objective**: the token-language grammar, its defaults and traps, and a grammar that is a copy set against one that is a source

Sections:
- The Grammar
- Defaults and Traps
- Complete Examples
- Equivalence with JSON
- A Grammar That Is a Source Versus a Grammar That Is a Copy

### Appendix C: Model Format Reference

**Learning objective**: the metamodel JSON: places, transitions, arcs, constraints, views, parameters, identity and change

Sections:
- Top-Level Structure
- Places
- Transitions
- Arcs
- Constraints
- Views
- Parameters and Other Fields
- Simulation
- Identity and Change
- Minimal Example

### Appendix D: Glossary

**Learning objective**: definitions from arc to zero-knowledge proof, including BeatScript, content-ID and grammar vocabulary

Sections:
- Ecosystem Vocabulary

### Appendix E: Categorical Foundations

**Learning objective**: the structure the book stands on, what composition keeps and loses, the evidence for the composition claim, and the shapes BeatScript shares with it

Sections:
- Symmetric Monoidal Categories
- Petri Nets as Free SMCs
- Functors: Structure-Preserving Maps
- Tropical Past, Predicate Future
- Net Types as Sub-SMCs
- Where the Free Structure Stops: Two Boundaries
- Composition Preserves Safety, Not Liveness
- The Composition-Views Evidence
- The Same Shapes in BeatScript
- References
