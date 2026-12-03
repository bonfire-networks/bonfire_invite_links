defmodule Bonfire.Invite.Links do
  @moduledoc "./README.md" |> File.stream!() |> Enum.drop(1) |> Enum.join()

  use Bonfire.Common.Repo
  alias Bonfire.InviteLink
  use Bonfire.Common.Utils
  use Arrows

  @doc "Creates an invite link. Only a user with the `:invite` verb on the instance can, whatever the signup mode, unless `skip_boundary_check: true`."
  def create(user, attrs, opts \\ []) do
    if skip_check?(opts) or may_invite?(user) do
      do_create(attrs)
    else
      {:error, :not_permitted}
    end
  end

  defp skip_check?(opts), do: opts[:skip_boundary_check] == true

  defp may_invite?(nil), do: false

  # without boundaries nobody may invite
  defp may_invite?(user) do
    boundaries = maybe_module(Bonfire.Boundaries)
    not is_nil(boundaries) and boundaries.can?(user, :invite, :instance) == true
  end

  defp do_create(attrs) do
    repo().transact_with(fn ->
      with {:ok, invite} <- repo().insert(InviteLink.changeset(attrs)) do
        {:ok, invite}
      end
    end)
  end

  def redeem(%InviteLink{} = invite) do
    if !redeemable?(invite),
      do: raise(l("Sorry, this invite is no longer valid."))

    # the use is taken in the update itself, so two redemptions racing for the last use can't both get it
    case from(r in InviteLink,
           update: [inc: [max_uses: -1]],
           where: r.id == ^invite.id and (is_nil(r.max_uses) or r.max_uses > 0)
         )
         |> repo().update_all([]) do
      {0, _} -> raise(l("Sorry, this invite is no longer valid."))
      result -> result
    end
  end

  def redeem(invite_id) when is_binary(invite_id) do
    get(invite_id) ~> redeem()
  end

  def redeem(_) do
    nil
  end

  def query(filters, _opts \\ []) do
    InviteLink
    |> query_filter(filters)
  end

  def one(filters, opts \\ []) do
    query(filters, opts)
    |> repo().single()
  end

  def get(id, opts \\ []) do
    if is_uid?(id), do: one([id: id], opts)
  end

  @doc "Lists a page of invite links, for a user who may invite (or with `skip_boundary_check: true`)."
  def list_paginated(filters, opts \\ []) do
    if skip_check?(opts) or may_invite?(current_user(opts)) do
      query(filters, opts)
      # return a page of items (reverse chronological) + pagination metadata
      |> repo().many_paginated(opts[:paginate])
    else
      {:error, :not_permitted}
    end
  end

  def redeemable?(%InviteLink{} = invite) do
    (is_nil(invite.max_uses) or invite.max_uses > 0) and
      !expired?(invite)
  end

  def redeemable?(invite_id) when is_binary(invite_id) do
    one(id: invite_id) ~> redeemable?()
  end

  def date_expires(%InviteLink{} = invite) do
    created = DatesTimes.date_from_pointer(invite)
    # |> debug()

    if invite.max_days_valid && invite.max_days_valid > 0 do
      DateTime.add(created, invite.max_days_valid * 24 * 60 * 60, :second)
    end
  end

  def expired?(%InviteLink{} = invite) do
    date_expires = date_expires(invite)

    # no expiry date == no limit
    if date_expires do
      case DateTime.compare(date_expires, DateTime.utc_now()) do
        # expiry_date still in the future == not expired
        :gt -> false
        _other -> true
      end
    else
      false
    end
  end

  def delete(invite, opts \\ [])

  @doc "Deletes an invite link. Only an instance admin can (invites have no owner), unless `skip_boundary_check: true`."
  def delete(%InviteLink{} = invite, opts) do
    accounts = maybe_module(Bonfire.Me.Accounts)

    if skip_check?(opts) or (accounts && accounts.is_admin!(current_user(opts))) do
      Bonfire.Common.Repo.Delete.hard_delete(invite)
    else
      {:error, :not_permitted}
    end
  end

  def delete(id, opts) when is_binary(id) do
    get(id, opts)
    ~> delete(opts)
  end

  # TODO?
  # def delete_all_old do
  #   repo().delete_all(query)
  # end
end
