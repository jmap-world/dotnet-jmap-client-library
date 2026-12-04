// SPDX-License-Identifier: MPL-2.0
// Copyright (c) 2026 Aryan Ameri

namespace Jmap.Client.Tests;

internal sealed class PlaceholderTests
{
    [Test]
    internal async Task Placeholder_names_its_assembly()
    {
        string? assemblyName = typeof(Placeholder).Assembly.GetName().Name;

        await Assert.That(assemblyName).IsEqualTo(Placeholder.AssemblyName);
    }
}
