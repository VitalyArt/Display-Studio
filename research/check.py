"""Compare our schema with static .NET array initializers. Never load executable code."""
import json
import re
import sys

import dnfile
from dncil.cil.body.reader import read_method_body_from_bytes

pe = dnfile.dnPE(sys.argv[1])
tables = pe.net.mdtables
fields = {x.row_index for c in tables.TypeDef if str(c.TypeName) == "CommandType"
          for x in c.FieldList}
names = {int.from_bytes(a.Value.value, "little"): str(a.Parent.row.Name)
         for a in tables.Constant if a.Parent.table is tables.Field
         and a.Parent.row_index in fields}
arrays = {a.Field.row_index: pe.get_data(a.Rva, 11) for a in tables.FieldRva}
ctor = next(x.row for c in tables.TypeDef if str(c.TypeName) == "Nuvoton"
            for x in c.MethodList if str(x.row.Name) == ".ctor")
body = read_method_body_from_bytes(pe.get_data(ctor.Rva, 200000))
stack = []
commands = {}
for ins in body.instructions:
    op = ins.opcode.name
    if op.startswith("ldc.i4"):
        stack.append(ins.operand if ins.operand is not None else op.split(".")[-1])
    elif op == "ldtoken" and len(stack) >= 2:
        key, length = map(int, stack[-2:])
        data = arrays.get(ins.operand.value & 0xffffff, b"")[:length]
        m = re.fullmatch(rb"(58|5b)([0-9:;<>?A-Z]{5})(?:000)?\r", data)
        if m:
            code = m[2].decode()
            commands.setdefault(code, {}).setdefault(m[1], set()).add(names[key])
        stack.clear()

print("|Настройка|Код|CommandType в DLL|")
print("|---|---|---|")
for item in json.load(sys.stdin):
    directions = commands[item["code"]]
    common = directions[b"58"] & directions[b"5b"]
    if not common:
        raise ValueError(item["id"])
    print(f'|{item["id"]}|{item["code"]}|{", ".join(sorted(common))}|')
