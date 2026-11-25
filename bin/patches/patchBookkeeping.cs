using System;
using System.IO;
using System.Linq;
using Mono.Cecil;
using Mono.Cecil.Cil;

class PatchBookkeeping
{
    static void Require(bool condition, string message)
    {
        if (!condition) throw new InvalidOperationException(message);
    }

    static bool Local(Instruction i, Code code, VariableDefinition v)
    {
        return i.OpCode.Code == code && i.Operand == v;
    }

    static bool LengthCall(Instruction i)
    {
        var m = i.Operand as MethodReference;
        return i.OpCode == OpCodes.Callvirt && m != null &&
            m.DeclaringType.FullName == "System.Collections.BitArray" &&
            m.Name == "get_Length";
    }

    static void ExpandBranches(MethodDefinition method)
    {
        foreach (var i in method.Body.Instructions)
        {
            switch (i.OpCode.Code)
            {
                case Code.Br_S: i.OpCode = OpCodes.Br; break;
                case Code.Brfalse_S: i.OpCode = OpCodes.Brfalse; break;
                case Code.Brtrue_S: i.OpCode = OpCodes.Brtrue; break;
                case Code.Beq_S: i.OpCode = OpCodes.Beq; break;
                case Code.Bge_S: i.OpCode = OpCodes.Bge; break;
                case Code.Bgt_S: i.OpCode = OpCodes.Bgt; break;
                case Code.Ble_S: i.OpCode = OpCodes.Ble; break;
                case Code.Blt_S: i.OpCode = OpCodes.Blt; break;
                case Code.Bne_Un_S: i.OpCode = OpCodes.Bne_Un; break;
                case Code.Bge_Un_S: i.OpCode = OpCodes.Bge_Un; break;
                case Code.Bgt_Un_S: i.OpCode = OpCodes.Bgt_Un; break;
                case Code.Ble_Un_S: i.OpCode = OpCodes.Ble_Un; break;
                case Code.Blt_Un_S: i.OpCode = OpCodes.Blt_Un; break;
                case Code.Leave_S: i.OpCode = OpCodes.Leave; break;
            }
        }
    }

    static int Main(string[] args)
    {
        int offset;
        if (args.Length != 3 || !int.TryParse(args[2], out offset) || offset < 0)
        {
            Console.Error.WriteLine("Usage: patchBookkeeping <input.exe> <output.exe> <offset>");
            return 1;
        }

        try
        {
            Require(Path.GetFullPath(args[0]) != Path.GetFullPath(args[1]),
                "Input and output must be different files");
            using (var assembly = AssemblyDefinition.ReadAssembly(args[0]))
            {
                var module = assembly.MainModule;
                var checker = module.Types.Single(t => t.FullName == "FlagUniqueKmers.KmerChecker");
                Require(assembly.Name.Version == new Version(1, 11, 0, 0),
                    "Expected FlagUniqueKmers assembly version 1.11.0.0");
                Require(checker.Fields.Single(f => f.Name == "GenomePosition").FieldType.MetadataType == MetadataType.Int32,
                    "GenomePosition is not Int32");
                var main = checker.Methods.Single(m => m.Name == "Main" && m.Parameters.Count == 2);
                var code = main.Body.Instructions.ToArray();
                var vars = main.Body.Variables;
                Require(vars.Count > 9 && vars[7].VariableType.MetadataType == MetadataType.Int64 &&
                    vars[8].VariableType.MetadataType == MetadataType.Int32 &&
                    vars[9].VariableType.MetadataType == MetadataType.Int32,
                    "Unexpected finalization locals");
                var oldPos = vars[7];
                var tempPos = vars[8];

                // Check the initialization already present in the input assembly.
                var init = code.Where(i => i.OpCode == OpCodes.Stfld &&
                    i.Operand is FieldReference && ((FieldReference)i.Operand).Name == "GenomePosition" &&
                    i.Previous != null && (i.Previous.OpCode == OpCodes.Ldc_I4_0 ||
                    i.Previous.OpCode == OpCodes.Ldc_I4)).ToArray();
                Require(init.Length == 1, "Expected one counter initialization");
                int initial = init[0].Previous.OpCode == OpCodes.Ldc_I4_0 ? 0 : (int)init[0].Previous.Operand;
                Require(initial == offset, "Offset does not match the input assembly's counter initialization");

                // Match the original end-of-pass negative-position check.
                var checks = code.Where(i => Local(i, Code.Ldloc_S, oldPos) &&
                    i.Next != null && i.Next.OpCode == OpCodes.Ldc_I4_0 &&
                    i.Next.Next != null && i.Next.Next.OpCode == OpCodes.Conv_I8 &&
                    i.Next.Next.Next != null && i.Next.Next.Next.OpCode == OpCodes.Blt_S).ToArray();
                Require(checks.Length == 1, "Expected exactly one original finalization check");
                var check = checks[0];
                var branch = check.Next.Next.Next;
                var first = branch.Next;
                var end = (Instruction)branch.Operand;
                Require(first != null && end.Offset > first.Offset, "Unexpected finalization branch");
                var region = code.Where(i => i.Offset >= first.Offset && i.Offset < end.Offset).ToArray();
                var zeroStores = region.Where(i => Local(i, Code.Stloc_S, tempPos) &&
                    i.Previous.OpCode == OpCodes.Ldc_I4_0).ToArray();
                var lengths = region.Where(i => LengthCall(i) && i.Next.OpCode == OpCodes.Add).ToArray();
                Require(zeroStores.Length == 1 && lengths.Length == 2,
                    "Unexpected chromosome-offset arithmetic");
                Require(lengths[0].Next.Next.OpCode == OpCodes.Conv_I8 &&
                    Local(lengths[1].Next.Next, Code.Stloc_S, tempPos),
                    "Unexpected chromosome-offset comparison or accumulation");
                Require(code.Count(i => i.Operand == tempPos) == 5 &&
                    region.Count(i => i.Operand == tempPos) == 5,
                    "Unexpected uses of chromosome-offset local");

                var il = main.Body.GetILProcessor();
                // Skip only the duplicate sentinel, not all negative positions.
                check.Next.OpCode = OpCodes.Ldc_I4_M1;
                branch.OpCode = OpCodes.Beq;

                // Decode the signed 32-bit counter as unsigned, then subtract the test offset.
                // oldPos is a local copy: dictionary values and duplicate handling are untouched.
                il.InsertBefore(first, il.Create(OpCodes.Ldloc, oldPos));
                il.InsertBefore(first, il.Create(OpCodes.Conv_U4));
                il.InsertBefore(first, il.Create(OpCodes.Conv_U8));
                il.InsertBefore(first, il.Create(OpCodes.Ldc_I8, (long)offset));
                il.InsertBefore(first, il.Create(OpCodes.Sub));
                il.InsertBefore(first, il.Create(OpCodes.Stloc, oldPos));
                il.InsertBefore(first, il.Create(OpCodes.Ldloc, oldPos));
                il.InsertBefore(first, il.Create(OpCodes.Ldc_I8, 0L));
                il.InsertBefore(first, il.Create(OpCodes.Bge, first));
                il.InsertBefore(first, il.Create(OpCodes.Ldstr, "Invalid decoded genomic position"));
                var ctor = module.ImportReference(typeof(InvalidOperationException).GetConstructor(new[] { typeof(string) }));
                il.InsertBefore(first, il.Create(OpCodes.Newobj, ctor));
                il.InsertBefore(first, il.Create(OpCodes.Throw));

                // Widen the cumulative chromosome offset, including both additions.
                tempPos.VariableType = module.TypeSystem.Int64;
                il.InsertBefore(zeroStores[0], il.Create(OpCodes.Conv_I8));
                foreach (var length in lengths)
                    il.InsertAfter(length, il.Create(OpCodes.Conv_I8));

                ExpandBranches(main);
                assembly.Write(args[1]);
                Console.WriteLine("Patched end-of-pass bookkeeping (offset: " + offset + ")");
                Console.WriteLine("GenomePosition, dictionary limit and duplicate handling unchanged");
            }
            return 0;
        }
        catch (Exception e)
        {
            Console.Error.WriteLine("ERROR: " + e.Message);
            return 1;
        }
    }
}
