defmodule Bonfire.Invite.Links.Web.InvitesLive do
  use Bonfire.UI.Common.Web, :stateful_component

  Bonfire.Common.Settings.declare_settings_category(:members_invites,
    name: l("Invites"),
    parent: :members_section,
    link: "/settings/instance/invites",
    scopes: [:instance],
    order: 2,
    access: [edit: :invite]
  )

  import Bonfire.Invite.Links

  Settings.declare_instance_tab(:invites, access: [edit: :invite])

  prop invites, :list, default: []

  def update(_assigns, socket) do
    with %{edges: invites, page_info: page_info} <- list_paginated([], socket: socket) do
      debug(invites, "mounting")

      {:ok,
       socket
       |> stream(:invites, invites)
       |> assign(page_info: page_info)}
    else
      # someone who may not invite sees an empty list (the template shows nothing to them), not an error
      _ ->
        {:ok,
         socket
         |> stream(:invites, [])
         |> assign(page_info: nil)}
    end
  end
end
