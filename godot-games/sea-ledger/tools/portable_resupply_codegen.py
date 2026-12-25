#!/usr/bin/env python3
"""Optional, stdout-only demonstration of one source-derived portable arithmetic rule.

Run: python3 portable_resupply_codegen.py --language luau|gdscript|javascript|all
     python3 portable_resupply_codegen.py --rule trade --language luau|gdscript|javascript|all
No source-tree writes, deployment, game-state mutation, or external dependencies.
The output is a candidate pure helper, not a replacement for any existing handler.

Original sources (roblox-games/mare-essentia, exact Git blobs):
- src/ServerScriptService/Services/Shipyard.luau e68e109726022de2c95bf049a92d208f109e5a7f:
  SUPPLY_COST = 4; cost() lines 160-161; handlers.BuySupplies lines 215-224.
- src/ServerScriptService/Services/State.luau a1cd23688d1180441f081f3dbe4cc6960ff93f1f:
  MAX_SUPPLIES = 300; maxSupplies() lines 297-298.
- src/ServerScriptService/Services/Harbor.luau cb2ff0c2eb7a65617103b0a7b1f7c5100a377352:
  costMult() lines 59-60.
- src/ReplicatedStorage/Shared/Harbor.luau 490cab6100acf4b080a33772adc9a3acb914ad87:
  COST_DISCOUNT levels 1..5.

Inputs are normalized BEFORE calling: coins integer 0..2**53-1, current
supplies integer 0..300, want a finite numeric amount with |want| <= 2**53-1
(negative or fractional values still follow the original floor/reject rule),
and harbor_level integer 1..5 from the existing harbor progression.
The surrounding engine must retain its original tonumber/default handling,
access validation, level resolution, transaction and messages; this helper
does not define malformed-state recovery. Rejection reports unchanged inputs
and zero purchased; unit_cost remains the quoted rule, not a charge.

Opt-in trade rule: exact Shared/TradeMath.luau blob
fcbdf672fd4b1708036af76b821cfdc4c0dd593d, lines 8–48. Resolve port/good
membership and default stock/event (1.0) in the original adapter; inputs
are finite numeric values and actual boolean produce/demand/buying flags.
Price/sell results must remain in the common exact integer range. No extra
clamping, default values or malformed-input behavior is introduced; capture,
stair and reel minigames are outside this arithmetic demonstration.
"""
import argparse
import json


# Neutral expression IR: fixed numeric rules only; no arbitrary code.
def ref(name):
    return ("ref", name)


def lit(value):
    return ("lit", value)


def op(name, *args):
    return (name, *args)


BASE_COST = 4
MAX_SUPPLIES = 300
DISCOUNTS = (0, 0.05, 0.10, 0.15, 0.20)

# Level lookup is one-based in this IR, corresponding to Harbor.COST_DISCOUNT.
ASSIGNMENTS = (
    ("discount", op("one_based_index", ref("discounts"), ref("harbor_level"))),
    ("unit_cost", op("max", lit(1), op("floor", op("mul", lit(BASE_COST), op("sub", lit(1), ref("discount")))))),
    ("room", op("sub", lit(MAX_SUPPLIES), ref("current"))),
    ("n", op("min", op("floor", ref("want")), ref("room"), op("floor", op("div", ref("coins"), ref("unit_cost"))))),
)
REJECT_IF = op("le", ref("n"), lit(0))
REJECT = (
    ("ok", lit(False)), ("purchased", lit(0)), ("unit_cost", ref("unit_cost")),
    ("coins", ref("coins")), ("supplies", ref("current")),
)
SUCCESS = (
    ("ok", lit(True)), ("purchased", ref("n")), ("unit_cost", ref("unit_cost")),
    ("coins", op("sub", ref("coins"), op("mul", ref("n"), ref("unit_cost")))),
    ("supplies", op("add", ref("current"), ref("n"))),
)



# TradeMath source constants. Names/parameters are stable and engine-neutral.
PRODUCE_MULT = 0.7
DEMAND_MULT = 1.4
STEP = 0.02
MIN_STOCK_MULT = 0.5
MAX_STOCK_MULT = 2.0
BASE_SELL_RATE = 0.88
MAX_SELL_RATE = 0.95
RECOVERY_RATE = 0.01


def clamp_stock(value):
    return op("clamp", value, lit(MIN_STOCK_MULT), lit(MAX_STOCK_MULT))


# Function signature, local expressions, return expression and GDScript type
# annotations. Luau/JS numbers follow the same double arithmetic.
TRADE_FUNCTIONS = (
    ("portable_trade_price",
     (("base_price", "float"), ("produce", "bool"), ("demand", "bool"),
      ("stock", "float"), ("event", "float")), "int",
     (("mult", op("select", ref("produce"), lit(PRODUCE_MULT),
                  op("select", ref("demand"), lit(DEMAND_MULT), lit(1.0)))),
      ("stock_value", clamp_stock(ref("stock")))),
     op("max", lit(1), op("floor", op("add",
        op("mul", op("mul", op("mul", ref("base_price"), ref("mult")),
                     ref("stock_value")), ref("event")), lit(0.5))))),
    ("portable_trade_sell_rate", (("bonus", "float"),), "float", (),
     op("clamp", op("add", lit(BASE_SELL_RATE), ref("bonus")),
        lit(BASE_SELL_RATE), lit(MAX_SELL_RATE))),
    ("portable_trade_sell_price",
     (("base_price", "float"), ("produce", "bool"), ("demand", "bool"),
      ("stock", "float"), ("rate", "float"), ("event", "float")), "int", (),
     op("max", lit(1), op("floor", op("mul",
        op("invoke", ref("portable_trade_price"), ref("base_price"), ref("produce"),
           ref("demand"), ref("stock"), ref("event")), ref("rate"))))),
    ("portable_trade_next_stock_mult",
     (("current", "float"), ("amount", "float"), ("buying", "bool")), "float",
     (("delta", op("mul", lit(STEP), ref("amount"))),),
     clamp_stock(op("select", ref("buying"), op("add", ref("current"), ref("delta")),
                    op("sub", ref("current"), ref("delta"))))),
    ("portable_trade_recover", (("current", "float"), ("dt", "float")), "float",
     (("rate", op("mul", lit(RECOVERY_RATE), ref("dt"))),),
     op("select", op("gt", ref("current"), lit(1)),
        op("fmax", lit(1), op("sub", ref("current"), ref("rate"))),
        op("fmin", lit(1), op("add", ref("current"), ref("rate"))))),
)


def expression(node, language):
    tag, *args = node
    if tag == "ref":
        return args[0]
    if tag == "lit":
        return json.dumps(args[0])
    cooked = [expression(arg, language) for arg in args]
    if tag == "one_based_index":
        index = cooked[1] if language == "luau" else f"({cooked[1]} - 1)"
        return f"{cooked[0]}[{index}]"
    if tag in ("max", "floor", "min"):
        prefix = {"luau": "math.", "gdscript": "", "javascript": "Math."}[language]
        if language == "gdscript":
            # floori returns an integer; mini/maxi retain integer intermediates.
            fn = {"floor": "floori", "min": "mini", "max": "maxi"}[tag]
            if tag == "min" and len(cooked) > 2:
                inner = f"{fn}({cooked[0]}, {cooked[1]})"
                for item in cooked[2:]:
                    inner = f"{fn}({inner}, {item})"
                return inner
        else:
            fn = tag
        return f"{prefix}{fn}({', '.join(cooked)})"
    if tag == "select":
        cond, yes, no = cooked
        if language == "luau":
            return f"(if {cond} then {yes} else {no})"
        if language == "gdscript":
            return f"({yes} if {cond} else {no})"
        return f"({cond} ? {yes} : {no})"
    if tag == "clamp":
        val, low, high = cooked
        if language == "luau":
            return f"math.clamp({val}, {low}, {high})"
        if language == "gdscript":
            return f"clampf({val}, {low}, {high})"
        return f"Math.min(Math.max({val}, {low}), {high})"
    if tag in ("fmin", "fmax"):
        fn = tag[1:]
        name = {"luau": "math." + fn, "gdscript": fn + "f", "javascript": "Math." + fn}[language]
        return f"{name}({', '.join(cooked)})"
    if tag == "invoke":
        return f"{cooked[0]}({', '.join(cooked[1:])})"
    if tag == "div" and language == "gdscript":
        # GDScript int / int truncates; source uses double then math.floor.
        return f"(float({cooked[0]}) / float({cooked[1]}))"
    symbol = {"add": "+", "sub": "-", "mul": "*", "div": "/", "le": "<=", "gt": ">"}.get(tag)
    if symbol is not None and len(cooked) == 2:
        return f"({cooked[0]} {symbol} {cooked[1]})"
    raise ValueError(f"Unsupported IR operation: {tag}")


def record(fields, language):
    separator = " = " if language == "luau" else ": "
    return "{" + ", ".join(
        (json.dumps(key) if language == "gdscript" else key)
        + separator + expression(value, language)
        for key, value in fields
    ) + "}"


def emit(language):
    # All branches, fields, and source arithmetic come from the same IR.
    params = "coins, current, want, harbor_level"
    if language == "luau":
        lines = [f"local function portable_buy_supplies({params})"]
        declaration, semicolon = "local ", ""
        discounts = "{" + ", ".join(map(str, DISCOUNTS)) + "}"
    elif language == "gdscript":
        lines = ["static func portable_buy_supplies(coins: int, current: int, want: float, harbor_level: int) -> Dictionary:"]
        declaration, semicolon = "var ", ""
        discounts = json.dumps(DISCOUNTS)
    elif language == "javascript":
        lines = [f"function portable_buy_supplies({params}) {{"]
        declaration, semicolon = "const ", ";"
        discounts = json.dumps(DISCOUNTS)
    else:
        raise ValueError(f"Unsupported target: {language}")
    lines.append(f"\t{declaration}discounts = {discounts}{semicolon}")
    for name, expr in ASSIGNMENTS:
        lines.append(f"\t{declaration}{name} = {expression(expr, language)}{semicolon}")
    test = expression(REJECT_IF, language)
    if language == "luau":
        lines.extend([f"\tif {test} then", f"\t\treturn {record(REJECT, language)}", "\tend"])
    elif language == "gdscript":
        lines.extend([f"\tif {test}:", f"\t\treturn {record(REJECT, language)}"])
    else:
        lines.extend([f"\tif {test} {{", f"\t\treturn {record(REJECT, language)};", "\t}"])
    lines.append(f"\treturn {record(SUCCESS, language)}{semicolon}")
    if language != "gdscript":
        lines.append("end" if language == "luau" else "}")
    return "\n".join(lines) + "\n"


def emit_trade(language):
    blocks = []
    for name, parameters, return_type, assignments, result in TRADE_FUNCTIONS:
        params = ", ".join(p for p, _ in parameters)
        if language == "luau":
            lines = [f"local function {name}({params})"]
            declaration, semicolon, closing = "local ", "", "end"
        elif language == "gdscript":
            typed = ", ".join(f"{p}: {t}" for p, t in parameters)
            lines = [f"static func {name}({typed}) -> {return_type}:"]
            declaration, semicolon, closing = "var ", "", None
        elif language == "javascript":
            lines = [f"function {name}({params}) {{"]
            declaration, semicolon, closing = "const ", ";", "}"
        else:
            raise ValueError(f"Unsupported target: {language}")
        for local_name, expr in assignments:
            lines.append(f"\t{declaration}{local_name} = {expression(expr, language)}{semicolon}")
        lines.append(f"\treturn {expression(result, language)}{semicolon}")
        if closing:
            lines.append(closing)
        blocks.append("\n".join(lines))
    return "\n\n".join(blocks) + "\n"


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--language", choices=("luau", "gdscript", "javascript", "all"), default="all")
    parser.add_argument("--rule", choices=("resupply", "trade"), default="resupply")
    args = parser.parse_args()
    target = args.language
    generator = emit if args.rule == "resupply" else emit_trade
    if target == "all":
        # Human-readable sections, not a single source file; select one to compile.
        for language in ("luau", "gdscript", "javascript"):
            print(f"=== {language} ===")
            print(generator(language), end="")
    else:
        print(generator(target), end="")


if __name__ == "__main__":
    main()
