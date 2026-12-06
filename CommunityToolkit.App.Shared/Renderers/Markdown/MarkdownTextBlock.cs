// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

#if HAS_UNO
    using CommunityToolkit.WinUI.Controls;
    using Microsoft.UI.Text;
    using ToolkitMTB = CommunityToolkit.WinUI.Controls.MarkdownTextBlock;
#else
    using ToolkitMTB = CommunityToolkit.WinUI.UI.Controls.MarkdownTextBlock;
#endif

namespace CommunityToolkit.App.Shared.Renderers;

/// <summary>
/// Provide an abstraction around the Toolkit MarkdownTextBlock for WinUI 3 and Uno in the same namespace (until 8.0).
/// On Uno this wraps the Labs MarkdownTextBlock, with the same typography as the one set in ToolkitDocumentationRenderer.xaml on Windows.
/// </summary>
public partial class MarkdownTextBlock : ToolkitMTB
{
    public MarkdownTextBlock()
    {
        // Note: TODO: We can't use win:IsTextSelectionEnabled in XAML, for some reason getting a XAML compiler issue...? Maybe confused by inheritance?
        IsTextSelectionEnabled = true;

#if HAS_UNO
        Config = new MarkdownConfig
        {
            Themes = new MarkdownThemes
            {
                H1FontSize = 28,
                H1Margin = new Thickness(0, 20, 0, 4),
                H2FontSize = 18,
                H2Margin = new Thickness(0, 20, 0, 0),
                H3FontSize = 16,
                H3Margin = new Thickness(0, 16, 0, 0),
                H4FontSize = 14,
                H4Margin = new Thickness(0, 16, 0, 0),
                H5FontSize = 14,
                H5FontWeight = FontWeights.Normal,
                H5Margin = new Thickness(0, 16, 0, 0),
                H6FontSize = 14,
                H6Margin = new Thickness(0, 16, 0, 0),
                ParagraphMargin = new Thickness(0, 0, 0, 12),
                ParagraphLineHeight = 20,
                InlineCodeFontSize = 12,
            },
        };

        // Expose links through the same event as the Windows control, so the documentation renderer can handle them for both
        OnLinkClicked += (_, e) =>
        {
            LinkClicked?.Invoke(this, new LinkClickedEventArgs(e.Uri.ToString()));

            e.Handled = true;
        };
#endif
    }

#if HAS_UNO
    // Set from XAML, the Labs control always wraps
    public TextWrapping TextWrapping { get; set; }

    public event EventHandler<LinkClickedEventArgs>? LinkClicked;
#endif
}

#if HAS_UNO
/// <summary>
/// Matches the event args of the Windows MarkdownTextBlock <c>LinkClicked</c> event.
/// </summary>
public class LinkClickedEventArgs(string link) : EventArgs
{
    public string Link { get; } = link;
}
#endif
