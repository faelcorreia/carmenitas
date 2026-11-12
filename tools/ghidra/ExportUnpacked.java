// Decompile the statically unpacked CARMEN image.
//
// The image is a flat 16-bit real-mode memory snapshot:
//   0x00000-0x0ffff  DGROUP
//   0x100d0-0x13a2f  code (entry at 0x100d0)
//
// Usage:
//   ExportUnpacked.java <outDir> <codeStart> <codeEnd> <seeds...>
//
// Seeds are hex addresses. The script disassembles and creates a function at
// each seed, then follows direct call flow targets inside [codeStart, codeEnd).

import ghidra.app.script.GhidraScript;
import ghidra.app.cmd.disassemble.DisassembleCommand;
import ghidra.app.cmd.function.CreateFunctionCmd;
import ghidra.app.decompiler.DecompInterface;
import ghidra.app.decompiler.DecompileResults;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.Function;
import ghidra.program.model.listing.FunctionManager;
import ghidra.program.model.listing.Instruction;
import ghidra.program.model.listing.InstructionIterator;
import ghidra.program.model.listing.Program;
import ghidra.util.task.ConsoleTaskMonitor;

import java.io.File;
import java.io.PrintWriter;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Set;

public class ExportUnpacked extends GhidraScript {

    private long codeStart;
    private long codeEnd;

    @Override
    public void run() throws Exception {
        String[] args = getScriptArgs();
        if (args.length < 3) {
            println("usage: ExportUnpacked.java <outDir> <codeStart> <codeEnd> [seeds]");
            return;
        }
        File outDir = new File(args[0]);
        File fnDir = new File(outDir, "functions");
        if (!fnDir.exists() && !fnDir.mkdirs()) {
            throw new RuntimeException("cannot create " + fnDir);
        }
        codeStart = Long.parseLong(args[1].toLowerCase().replace("0x", ""), 16);
        codeEnd = Long.parseLong(args[2].toLowerCase().replace("0x", ""), 16);

        Program program = currentProgram;
        FunctionManager fm = program.getFunctionManager();
        ConsoleTaskMonitor monitor = new ConsoleTaskMonitor();
        println("image base: " + program.getImageBase());
        println("existing functions: " + fm.getFunctionCount());

        Deque<Address> work = new ArrayDeque<>();
        Set<Long> seen = new LinkedHashSet<>();
        if (args.length > 3 && !args[3].isEmpty()) {
            for (String raw : args[3].split(",")) {
                String s = raw.trim();
                if (s.isEmpty()) continue;
                long v = Long.parseLong(s.toLowerCase().replace("0x", ""), 16);
                if (seen.add(v)) work.add(toAddr(v));
            }
        }
        // Always seed the original entry point.
        for (long v : new long[]{0x100d0L}) {
            if (seen.add(v)) work.add(toAddr(v));
        }

        int created = 0, failed = 0, scanned = 0;
        while (!work.isEmpty()) {
            Address a = work.removeFirst();
            scanned++;
            if (a.getOffset() < codeStart || a.getOffset() >= codeEnd) continue;
            Function containing = fm.getFunctionContaining(a);
            if (containing != null) {
                followCalls(containing, fm, work, seen);
                continue;
            }
            try {
                DisassembleCommand dis = new DisassembleCommand(a, null, true);
                dis.applyTo(program, monitor);
                CreateFunctionCmd cmd = new CreateFunctionCmd(a);
                if (cmd.applyTo(program, monitor)) {
                    Function f = fm.getFunctionAt(a);
                    if (f != null) {
                        created++;
                        followCalls(f, fm, work, seen);
                    }
                } else {
                    failed++;
                }
            } catch (Exception e) {
                failed++;
            }
        }
        println("created=" + created + " failed=" + failed
                + " scanned=" + scanned + " seeds=" + seen.size());

        DecompInterface decomp = new DecompInterface();
        decomp.openProgram(program);
        List<Function> functions = new ArrayList<>();
        for (Function f : fm.getFunctions(true)) functions.add(f);
        functions.sort((a, b) -> Long.compare(a.getEntryPoint().getOffset(),
                                              b.getEntryPoint().getOffset()));

        StringBuilder index = new StringBuilder();
        index.append("{\n  \"image_base\": \"").append(program.getImageBase()).append("\",\n");
        index.append("  \"function_count\": ").append(functions.size()).append(",\n");
        index.append("  \"functions\": [\n");
        int written = 0;
        for (int i = 0; i < functions.size(); i++) {
            Function f = functions.get(i);
            long off = f.getEntryPoint().getOffset();
            String name = f.getName();
            String c;
            try {
                DecompileResults res = decomp.decompileFunction(f, 120, monitor);
                if (res != null && res.decompileCompleted()
                        && res.getDecompiledFunction() != null) {
                    c = res.getDecompiledFunction().getC();
                } else {
                    c = "// decompilation failed: "
                        + (res == null ? "null" : res.getErrorMessage()) + "\n";
                }
            } catch (Exception e) {
                c = "// decompilation exception: " + e + "\n";
            }
            String file = String.format("functions/0x%05x.c", off);
            try (PrintWriter pw = new PrintWriter(new File(outDir, file), "UTF-8")) {
                pw.println("// name: " + name);
                pw.println("// address: 0x" + Long.toHexString(off));
                pw.println(String.format("// body: 0x%05x-0x%05x",
                        off, f.getBody().getMaxAddress().getOffset()));
                pw.println("// calling_convention: " + f.getCallingConventionName());
                pw.println();
                pw.print(c);
                if (!c.endsWith("\n")) pw.println();
            }
            written++;
            index.append("    {\"address\": \"0x").append(Long.toHexString(off))
                 .append("\", \"name\": \"").append(name).append("\", \"file\": \"")
                 .append(file).append("\"}");
            index.append(i + 1 < functions.size() ? ",\n" : "\n");
        }
        index.append("  ]\n}\n");
        try (PrintWriter pw = new PrintWriter(new File(outDir, "index.json"), "UTF-8")) {
            pw.print(index);
        }
        println("decompiled=" + written + " out=" + outDir.getAbsolutePath());
        decomp.dispose();
    }

    private void followCalls(Function f, FunctionManager fm,
                             Deque<Address> work, Set<Long> seen) {
        if (f == null || f.getBody() == null) return;
        InstructionIterator it = currentProgram.getListing().getInstructions(f.getBody(), true);
        while (it.hasNext()) {
            Instruction ins = it.next();
            if (!ins.getFlowType().isCall()) continue;
            for (Address target : ins.getFlows()) {
                long v = target.getOffset();
                if (v < codeStart || v >= codeEnd) continue;
                if (seen.contains(v)) continue;
                if (fm.getFunctionContaining(target) != null) continue;
                seen.add(v);
                work.add(target);
            }
        }
    }
}
