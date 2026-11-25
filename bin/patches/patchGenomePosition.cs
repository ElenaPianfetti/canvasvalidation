
using System;
using System.Linq;
using Mono.Cecil;
using Mono.Cecil.Cil;

class PatchGenomePosition
{
    static int Main(string[] args)
    {
        if (args.Length != 3)
        {
            Console.Error.WriteLine(
                "Usage: patchGenomePosition <input.exe> <output.exe> <start_position>"
            );
            return 1;
        }

        int startPosition;

        if (!int.TryParse(args[2], out startPosition) ||
            startPosition < 0)
        {
            Console.Error.WriteLine("ERROR: Invalid start position");
            return 1;
        }

        var assembly = AssemblyDefinition.ReadAssembly(args[0]);

        var checker = assembly.MainModule.Types.Single(
            t => t.FullName == "FlagUniqueKmers.KmerChecker"
        );

        var genomePosition = checker.Fields.Single(
            f => f.Name == "GenomePosition"
        );

        // Only the historical 32-bit version is suitable.
        if (genomePosition.FieldType.MetadataType != MetadataType.Int32)
        {
            Console.Error.WriteLine(
                "ERROR: GenomePosition is not a 32-bit integer"
            );
            return 1;
        }

        var main = checker.Methods.Single(
            m => m.Name == "Main" && m.Parameters.Count == 2
        );

        int patched = 0;

        foreach (var instruction in main.Body.Instructions)
        {
            if (instruction.OpCode != OpCodes.Stfld)
                continue;

            var field = instruction.Operand as FieldReference;

            if (field == null ||
                field.Name != "GenomePosition" ||
                field.DeclaringType.FullName != checker.FullName)
                continue;

            // The initialization sequence is:
            // ldarg.0
            // ldc.i4.0
            // stfld int32 KmerChecker::GenomePosition
            //
            // Ignore other writes, including counter increments.

            var load = instruction.Previous;

            if (load == null || load.OpCode != OpCodes.Ldc_I4_0)
                continue;

            load.OpCode = OpCodes.Ldc_I4;
            load.Operand = startPosition;

            patched++;
        }

        if (patched != 1)
        {
            Console.Error.WriteLine(
                "ERROR: Expected one initialization, found " + patched
            );
            return 1;
        }

        assembly.Write(args[1]);

        Console.WriteLine(
            "Patched GenomePosition: 0 -> " + startPosition
        );

        return 0;
    }
}
