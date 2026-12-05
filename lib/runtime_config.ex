defmodule Bonfire.Invite.Links.RuntimeConfig do
  @behaviour Bonfire.Common.ConfigModule
  def config_module, do: true

  @doc """
  NOTE: you can override this default config in your app's `runtime.exs`, by placing similarly-named config keys below the `Bonfire.Common.Config.LoadExtensionsConfig.load_configs()` line
  """
  def config do
    import Config

    # Who may open this extension's instance settings tab (`Bonfire.UI.Me.InstanceSettings`): `edit:` may change it, `read:` may only look. Keyword lists, so a flavour can override one field without restating the tab.
    config :bonfire_ui_me, Bonfire.UI.Me.InstanceSettings,
      tabs: [invites: [access: [edit: :invite]]]
  end
end
