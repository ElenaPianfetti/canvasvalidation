
using System;
using System.Linq;
using Mono.Cecil;
using Mono.Cecil.Cil;

class PatchKmerLimit
{
    static int Main(string[] args)
    {
        if (args.Length != 3)
        {
            Console.Error.WriteLine("Usage: patchKmerLimit <input_assembly> <output_assembly> <limit>");
            return 1;
        }

        int limit;
        if (!int.TryParse(args[2], out limit) || limit <= 0)
        {
            Console.Error.WriteLine("ERROR: Invalid dictionary limit");
            return 1;
        }

        var assembly = AssemblyDefinition.ReadAssembly(args[0]);
        var module = assembly.MainModule;

        var checker = module.Types.Single(
            t => t.FullName == "FlagUniqueKmers.KmerChecker"
        );

        var initializer = checker.Methods.Single(
            m => m.Name == ".cctor"
        );

        int patched = 0;

        foreach (var instruction in initializer.Body.Instructions)
        {
            if (instruction.OpCode == OpCodes.Ldc_I4 && instruction.Operand is int && (int)instruction.Operand == 400000000)
            {
                instruction.Operand = limit;
                patched++;
            }
        }

        if (patched != 1)
        {
            Console.Error.WriteLine("ERROR: Expected one dictionary limit, found " + patched);
            return 1;
        }

        assembly.Write(args[1]);

        Console.WriteLine("Patched MaxDictEntries: 400000000 -> " + limit);

        return 0;
    }
}
