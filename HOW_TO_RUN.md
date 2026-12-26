# How to run fir-accel

## 1. Install the tools

You need:

| Tool | Why | Version |
|---|---|---|
| Verilator | compiles the SystemVerilog design and testbench into a simulator | 5.052 (tested); older 5.x may fail on the class-based testbench |
| z3 | solver that Verilator uses for constrained `randomize()` | any recent |
| make, g++, python3 | build the simulator that Verilator generates | any recent |

**Arch Linux**

```
sudo pacman -S verilator z3 make gcc python
```

**macOS** (with Homebrew)

```
brew install verilator z3
```

**Ubuntu / Debian.** The `apt` Verilator is too old, so build version 5.052
from source (takes about 10-15 minutes):

```
sudo apt-get install -y git make autoconf g++ flex bison help2man perl python3 \
    libfl2 libfl-dev zlib1g zlib1g-dev ccache z3
git clone --depth 1 --branch v5.052 https://github.com/verilator/verilator.git
cd verilator
autoconf && ./configure && make -j"$(nproc)" && sudo make install
cd ..
```

Install z3 **before** building Verilator, so Verilator finds it.

Check the install:

```
verilator --version     # should print Verilator 5.052 or newer
z3 --version
```

**UVM library** (only needed for `make uvm`). This is the Accellera UVM library
with small changes so that Verilator accepts it:

```
git clone https://github.com/verilator/uvm.git ~/tools/uvm-verilator
git -C ~/tools/uvm-verilator checkout 656f20d    # the version tested here
```

If you put it somewhere else, add `UVM_HOME=/your/path` to the `make uvm` command.

## 2. Run the tests

From the `fir-accel` folder:

```
make test          # build and run every test, stop at the first failure
```

Other commands:

```
make test_sb       # run one test: test_model, test_delay, test_mac,
                   # test_txn, test_drv, test_sb or test_corners
make uvm           # run the UVM testbench with 20 random seeds
make uvm SEEDS=5   # the same with fewer seeds
make lint          # check the RTL with all Verilator warnings on
make clean         # delete the build output (obj_dir/)
```

## 3. What a passing run looks like

Each test prints its name, then a PASS line, for example:

```
== test_delay
DELAY LINE PASS (0 errors)
== test_corners
CORNERS PASS
All tests passed.
```

`All tests passed.` at the end means every test passed. If a test fails,
`make` stops there and prints the FAIL or MISMATCH lines.

`make uvm` takes a minute or two to build the first time. Then it prints one line
per seed:

```
seed 1 PASS  input 100%, spacing 100%, -1x-1 100%, output 100%, reset while busy 100%
```

## 4. If something goes wrong

| Problem | Fix |
|---|---|
| `verilator: command not found` | Verilator is not installed or not on your `PATH` (step 1) |
| Errors about `class`, `randomize`, `mailbox` or clocking blocks | Your Verilator is too old: install 5.052 |
| `randomize failed`, or an error that mentions a solver or z3 | Install z3, then rebuild Verilator if you built it from source |
| `UVM library not found` | Clone it (step 1), or set `UVM_HOME` |
| A UVM seed fails | Open `obj_dir/uvm/seed_<n>.log` |
| `make` fails but prints no FAIL or MISMATCH line | A build was interrupted: run `make clean`, then try again |
| A test fails to build | Open `obj_dir/<test name>/build.log` for the full error |
