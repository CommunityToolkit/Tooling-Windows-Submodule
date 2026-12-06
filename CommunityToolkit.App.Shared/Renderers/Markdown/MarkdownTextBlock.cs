// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

using CommunityToolkit.WinUI.Controls;
using Microsoft.UI.Text;
using ToolkitMTB = CommunityToolkit.WinUI.Controls.MarkdownTextBlock;

namespace CommunityToolkit.App.Shared.Renderers;

/// <summary>
/// Wraps the Labs MarkdownTextBlock to render the documentation with the default Windows typography / design guidelines.
/// </summary>
public partial class MarkdownTextBlock : ToolkitMTB
{
    public MarkdownTextBlock()
    {
        IsTextSelectionEnabled = true;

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

        // Expose links through a simpler event, so that the documentation renderer can handle them
        OnLinkClicked += (_, e) =>
        {
            LinkClicked?.Invoke(this, new LinkClickedEventArgs(e.Uri.ToString()));

            e.Handled = true;
        };
    }

    public event EventHandler<LinkClickedEventArgs>? LinkClicked;
}

/// <summary>
/// Event args for <see cref="MarkdownTextBlock.LinkClicked"/>.
/// </summary>
public class LinkClickedEventArgs(string link) : EventArgs
{
    public string Link { get; } = link;
}