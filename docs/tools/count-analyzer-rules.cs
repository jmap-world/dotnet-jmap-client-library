// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

#:package Microsoft.CodeAnalysis.CSharp.Workspaces@5.12.0
#:property TreatWarningsAsErrors=false
#:property PublishAot=false
using System.Reflection;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.Diagnostics;

var rules = new Dictionary<string, DiagnosticDescriptor>();
foreach (var path in args)
{
    Assembly asm;
    try { asm = Assembly.LoadFrom(path); } catch (Exception e) { Console.Error.WriteLine($"load {path}: {e.Message}"); continue; }
    Type[] types;
    try { types = asm.GetTypes(); } catch (ReflectionTypeLoadException e) { types = e.Types.Where(t => t is not null).ToArray()!; }
    foreach (var t in types)
    {
        if (t is null || t.IsAbstract || !typeof(DiagnosticAnalyzer).IsAssignableFrom(t)) continue;
        var attr = t.GetCustomAttribute<DiagnosticAnalyzerAttribute>();
        if (attr is null || !attr.Languages.Contains(LanguageNames.CSharp)) continue;
        try
        {
            if (Activator.CreateInstance(t) is DiagnosticAnalyzer a)
                foreach (var d in a.SupportedDiagnostics) rules.TryAdd(d.Id, d);
        }
        catch (Exception e) { Console.Error.WriteLine($"create {t.FullName}: {e.GetType().Name}"); }
    }
}
string Prefix(string id) => new string(id.TakeWhile(char.IsLetter).ToArray());
foreach (var g in rules.Values.GroupBy(d => Prefix(d.Id)).OrderBy(g => g.Key))
{
    var off = g.Where(d => !d.IsEnabledByDefault).Select(d => d.Id).OrderBy(x => x).ToList();
    Console.WriteLine($"{g.Key}: {g.Count()} rules, {g.Count() - off.Count} on by default, {off.Count} off by default");
    if (Environment.GetEnvironmentVariable("LIST") == g.Key) Console.WriteLine("  off: " + string.Join(' ', off));
}
