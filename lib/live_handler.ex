defmodule Bonfire.Invite.Links.LiveHandler do
  use Bonfire.UI.Common.Web, :live_handler
  import Untangle

  def handle_event("generate", %{"invite_link" => attrs}, socket) do
    case Bonfire.Invite.Links.create(current_user_required!(socket), attrs) do
      {:ok, invite} ->
        {:noreply,
         socket
         |> assign_flash(:info, "New invite generated!")
         |> stream_insert(:invites, invite, at: 0)}

      other ->
        error(other, "Could not generate the invite")
        {:noreply, assign_flash(socket, :error, l("You are not allowed to generate invites."))}
    end
  end

  def handle_event("delete", %{"invite" => id}, socket) do
    case Bonfire.Invite.Links.delete(id, current_user: current_user_required!(socket)) do
      {:ok, _} ->
        {:noreply,
         socket
         |> assign_flash(:info, "Deleted")
         |> stream_delete(:invites, %{id: id})}

      other ->
        error(other, "Could not delete the invite")
        {:noreply, assign_flash(socket, :error, l("You are not allowed to delete invites."))}
    end
  end

  def handle_event("load_more", attrs, socket) do
    case Bonfire.Invite.Links.list_paginated([],
           current_user: current_user(socket),
           paginate: attrs
         ) do
      %{edges: invites, page_info: page_info} ->
        {:noreply,
         socket
         |> stream(:invites, invites)
         |> assign(page_info: page_info)}

      other ->
        error(other, "Could not list the invites")
        {:noreply, socket}
    end
  end
end
