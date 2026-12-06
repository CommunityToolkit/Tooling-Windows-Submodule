// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

#if HAS_UNO
    using ToolkitMTB = Microsoft.UI.Xaml.Controls.TextBlock;
#else
    using ToolkitMTB = CommunityToolkit.WinUI.UI.Controls.MarkdownTextBlock;
#endif

namespace CommunityToolkit.App.Shared.Renderers;

/// <summary>
/// Provide an abstraction around the Toolkit MarkdownTextBlock for WinUI 3 in the same namespace (until 8.0) as well as a polyfill for Uno, which displays the raw text.
/// </summary>
public partial class MarkdownTextBlock : ToolkitMTB
{
    #if !HAS_UNO
    public MarkdownTextBlock()
    {
        // Note: TODO: We can't use win:IsTextSelectionEnabled in XAML, for some reason getting a XAML compiler issue...? Maybe confused by inheritance?
        IsTextSelectionEnabled = true;
    }
    #else
    //// Polyfill dummy for event callback
    #pragma warning disable CS0067 // Unused on purpose for polyfill
    public event EventHandler<LinkClickedEventArgs>? LinkClicked;
    #pragma warning restore CS0067 // Unused on purpose for polyfill
    #endif
}

#if HAS_UNO
//// Polyfill dummy for event callback
public class LinkClickedEventArgs : EventArgs { }
#endif
