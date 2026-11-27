# v2.2.3

Tracks the upstream `ncecere/litellm` **v2.2.3** release (from v2.1.0), whose
tested backend is LiteLLM **1.106.4**. The API change is purely additive: no
field is removed or retyped, so existing manifests keep working.

## Added

- **`JWTKeyMapping.keyHash`, with `keyHashRef` / `keyHashSelector`.** A mapping
  can now point at a key by its `sha256:` management identifier, which is
  exactly a `Key`'s external name, so a plain reference resolves it. The raw
  token no longer has to be routed through the Key's connection Secret into
  `keyWoSecretRef`, and never leaves LiteLLM. Requires LiteLLM 1.104.0 or
  later; `keyWoSecretRef` + `keyWoVersion` remain for older proxies.
- **`JWTKeyMapping.jwtIssuer`**: scope a mapping to one JWT issuer (LiteLLM
  1.104.0+).
- **`tpdLimit` (tokens per day)** on `Key`, `Team`, `Budget` and `Project`.
- **`Key.routerSettings`** gains `weights`, `optionalPreCallChecks`,
  `defaultRetries`, `notFoundErrorRetries` and `serviceUnavailableErrorRetries`.
  Upstream previously failed every read of a key that had any of these set
  outside Terraform.

Upstream also brings fixes for LiteLLM 1.104-1.106 behavior changes: deleted
keys detected again, `Agent` secret parameters, MCP OAuth scopes and
`mcp_info` flags, multi-worker credential and model reads, multi-line
credential values, and the raw key no longer appearing in `/key/info` query
strings (rotate keys that may already sit in proxy access logs). See the
upstream [v2.2.0](https://github.com/ncecere/terraform-provider-litellm/releases/tag/v2.2.0)
to [v2.2.3](https://github.com/ncecere/terraform-provider-litellm/releases/tag/v2.2.3)
notes.

## Fixed

- **A `Key` whose team has no organization was tainted on create.** LiteLLM
  returns no `organization_id` for it, and the compatibility patch that makes
  the attribute computed left it unknown after apply. OpenTofu then tainted the
  key and planned a replacement that upjet's `prevent_destroy` blocks, so the
  `Key` went `Synced=False` for good a minute after reporting `Ready`. It now
  resolves to null.
- **Deleting a `KeyBlock` or `TeamBlock` did not stay deleted.** Late
  initialization copied the observed `blocked: true` into the blocked `Key`'s
  or `Team`'s spec, which then re-blocked it as soon as the block was removed.
  `blocked` is no longer late-initialized on either kind.
- **Deleting a `TeamMember` did not stay deleted either**, for the same reason:
  the member's `User` had the team late-initialized into `spec.teams` and added
  itself back. `teams` is no longer late-initialized on `User`.
- **A `JWTKeyMapping` using `keyWoSecretRef` could not be deleted once its
  Secret was gone**, as happens when its `Key` and the Key's connection Secret
  are deleted first. Upstream's length validator on `key_wo` also runs on the
  refresh before destroy and rejected the now-empty value. The validator is
  dropped; create still refuses an empty key.
- **The shipped `User` and `TeamMember` examples raced.** Both added the same
  user to the same team (`User.teamsRefs` and the `TeamMember`). When the `User`
  won, the `TeamMember` could never be created; when it lost, the result
  depended on LiteLLM adopting the account. The `User` example now leaves the
  membership to the `TeamMember` and shows `teamsRefs` as a comment.

## Changed

- **LiteLLM 1.102.0 and later gate every organization endpoint behind an
  Enterprise license** (HTTP 403, reads included). The shipped `Team` example
  therefore no longer references the example `Organization`; the reference is
  kept as a comment. `Organization` and `OrganizationMember` still work against
  older or licensed proxies.
- The `JWTKeyMapping` examples use `keyHashRef` with `policy.resolve: Always`,
  so a mapping follows its `Key` if the key is ever re-issued. LiteLLM deletes a
  user's team keys when the user leaves the team, and from 1.102.0 deletes the
  key's mappings with it. The `Budget` examples set `tpdLimit`.

## Verified

All runs use the packaged image, installed by Crossplane 2.2.1 into a kind
cluster. Every example reconciles `Ready` and `Synced` in **both** API groups,
stays so across a poll interval, accepts in-place updates that are confirmed
against LiteLLM itself (including the new `tpdLimit`), deletes cleanly, and
leaves nothing behind on the proxy. Each run also deletes the `KeyBlock`,
`TeamBlock` and `TeamMember` mid-run and checks that the change sticks, and that
the `Key` LiteLLM drops with the membership is re-issued.

- **LiteLLM 1.106.4**: 22 of 22 objects, with the `JWTKeyMapping` following the
  re-issued `Key` through `keyHashRef`. A `keyWoSecretRef` mapping deletes
  cleanly after its `Key` and Secret are gone. `Organization`,
  `OrganizationMember` and `Project` report `LiteLLM Enterprise License
  Required` on this unlicensed proxy, and still delete cleanly.
- **LiteLLM 1.99.0**: 24 of 24 objects, with `Team` placed in an
  `Organization` and `JWTKeyMapping` mapped through `keyWoSecretRef`.

`Project` still needs LiteLLM Enterprise on every version.

## Upstream patches

`hack/patches/0001-crossplane-compatibility.patch` is rebased onto v2.2.3. None
of its fixes landed upstream. v2.2.0 started dropping a database prompt
from state once its version history confirms absence, but that check needs a
known `prompt_type`, which an observe-before-create read never has, so the
prompt-absence fix still applies.
