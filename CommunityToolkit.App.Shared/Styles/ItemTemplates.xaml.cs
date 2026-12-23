// Licensed to the .NET Foundation under one or more agreements.
// The .NET Foundation licenses this file to you under the MIT license.
// See the LICENSE file in the project root for more information.

namespace CommunityToolkit.App.Shared;

/// <summary>
/// Item templates for the sample metadata, using x:Bind so that no reflection is needed to bind to the metadata types.
/// </summary>
public sealed partial class ItemTemplates : ResourceDictionary
{
    public ItemTemplates()
    {
        this.InitializeComponent();
    }

    public static Visibility ToVisibility(bool? value) => value == true ? Visibility.Visible : Visibility.Collapsed;
}
