// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

string[] assemblyNames =
[
    Jmap.Core.Placeholder.AssemblyName,
    Jmap.Mail.Placeholder.AssemblyName,
    Jmap.Client.Placeholder.AssemblyName,
];
return Array.TrueForAll(assemblyNames, static name => name.Length > 0) ? 0 : 1;
