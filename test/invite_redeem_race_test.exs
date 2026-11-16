defmodule Bonfire.Invite.Links.RedeemRaceTest do
  @moduledoc "A one-use invite can be used up once, even when two signups redeem it at the same moment."
  use Bonfire.Invite.Links.DataCase, async: true
  @moduletag :backend

  alias Bonfire.Invite.Links

  defp one_use_invite! do
    {:ok, invite} =
      Links.create(nil, %{"max_uses" => 1, "max_days_valid" => 2}, skip_boundary_check: true)

    invite
  end

  defp uses_left(invite) do
    assert {:ok, fresh} = Links.get(id(invite))
    fresh.max_uses
  end

  # `1` when the call used the invite up, `0` when it was refused (raising or updating nothing)
  defp used_count(result) do
    case result do
      {1, _} -> 1
      _ -> 0
    end
  end

  defp try_redeem(invite) do
    Links.redeem(invite)
  rescue
    e -> {:error, e}
  end

  test "control: a sequential second redeem of a used-up invite is refused" do
    invite = one_use_invite!()

    assert 1 == used_count(try_redeem(invite))
    assert 0 == uses_left(invite)

    {:ok, fresh} = Links.get(id(invite))
    assert 0 == used_count(try_redeem(fresh))
    assert 0 == uses_left(invite)
  end

  test "two concurrent redeems of a max_uses 1 invite succeed exactly once" do
    invite = one_use_invite!()

    # both requests loaded the invite while it was still redeemable, then redeem it at the same time
    results =
      [invite, invite]
      |> Enum.map(fn i -> Task.async(fn -> try_redeem(i) end) end)
      |> Task.await_many()

    assert 1 == results |> Enum.map(&used_count/1) |> Enum.sum()
    assert 0 == uses_left(invite)
  end
end
