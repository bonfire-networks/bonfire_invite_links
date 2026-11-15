defmodule Bonfire.Invite.Links.EventPermissionsTest do
  @moduledoc """
  The invite events can be sent by any signed-in user, but the invites are the instance admins' to make, delete and list. The page that shows them is the only place that checks.

  The events are sent to the handler with a socket holding the sender, since a page without the invites list can't take the stream update the handler ends with.
  """
  use Bonfire.Invite.Links.ConnCase, async: false

  @moduletag capture_log: true

  alias Bonfire.Invite.Links.LiveHandler

  setup do
    admin_account = fake_account!()

    {:ok, admin} =
      fake_user!(admin_account) |> Bonfire.Me.Users.make_admin(skip_boundary_check: true)

    account = fake_account!()
    stranger = fake_user!(account)
    refute Bonfire.Me.Accounts.is_admin?(stranger)

    {:ok, invite} =
      Bonfire.Invite.Links.create(admin, %{"max_uses" => 1, "max_days_valid" => 2})

    {:ok,
     socket: socket_for(account, stranger),
     invite: invite,
     admin: admin,
     admin_account: admin_account}
  end

  defp socket_for(account, user) do
    socket = %Phoenix.LiveView.Socket{
      endpoint: @endpoint,
      private: %{live_temp: %{}, lifecycle: %Phoenix.LiveView.Lifecycle{}},
      assigns: %{
        __changed__: %{},
        flash: %{},
        __context__: %{
          current_account_id: account.id,
          current_user_id: user.id,
          current_user: user
        },
        current_account_id: account.id,
        current_user_id: user.id,
        current_user: user
      }
    }

    # the page's invites list, which the handler's stream updates go to
    Phoenix.LiveView.stream(socket, :invites, [])
  end

  defp count_invites, do: Bonfire.Common.Repo.aggregate(Bonfire.InviteLink, :count)

  test "a user who isn't an admin can't generate an invite", %{socket: socket} do
    before = count_invites()

    LiveHandler.handle_event(
      "generate",
      %{"invite_link" => %{"max_uses" => "", "max_days_valid" => ""}},
      socket
    )

    assert count_invites() == before,
           "a user who isn't an admin generated an invite"
  end

  test "a user without the invite verb can't generate an invite when the instance isn't invite-only",
       %{socket: socket} do
    previous = Bonfire.Common.Config.get(:invite_only)
    Bonfire.Common.Config.put(:invite_only, false)
    on_exit(fn -> Bonfire.Common.Config.put(:invite_only, previous) end)

    before = count_invites()

    LiveHandler.handle_event(
      "generate",
      %{"invite_link" => %{"max_uses" => "", "max_days_valid" => ""}},
      socket
    )

    assert count_invites() == before,
           "a user without the invite verb generated an invite"
  end

  test "a user who isn't an admin can't delete an invite", %{socket: socket, invite: invite} do
    assert {:ok, _} = Bonfire.Invite.Links.get(invite.id)

    LiveHandler.handle_event("delete", %{"invite" => invite.id}, socket)

    assert {:ok, _} = Bonfire.Invite.Links.get(invite.id),
           "a user who isn't an admin deleted an invite"
  end

  test "an admin loaded the way the page loads the current user can delete an invite", %{
    invite: invite
  } do
    admin_account = fake_account!()

    {:ok, admin} =
      fake_user!(admin_account) |> Bonfire.Me.Users.make_admin(skip_boundary_check: true)

    loaded = Bonfire.Me.Users.get_current(admin.id, admin_account.id)
    socket = socket_for(admin_account, loaded)

    LiveHandler.handle_event("delete", %{"invite" => invite.id}, socket)

    assert {:error, _} = Bonfire.Invite.Links.get(invite.id),
           "an admin was refused deleting an invite"
  end

  test "the admin who made an invite can delete it (control)", %{
    invite: invite,
    admin: admin,
    admin_account: admin_account
  } do
    LiveHandler.handle_event("delete", %{"invite" => invite.id}, socket_for(admin_account, admin))

    assert {:error, _} = Bonfire.Invite.Links.get(invite.id)
  end

  test "a user who isn't an admin isn't sent the instance's invites", %{
    socket: socket,
    invite: invite
  } do
    {:noreply, socket} = LiveHandler.handle_event("load_more", %{}, socket)

    sent_ids =
      case socket.assigns[:streams] do
        %{invites: %{inserts: inserts}} -> Enum.map(inserts, &elem(&1, 2).id)
        _ -> []
      end

    refute invite.id in sent_ids,
           "an invite the user doesn't own was sent to them"
  end
end
