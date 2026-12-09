# Confirmed publishing result returned by a provider adapter.
# `external_post_id` is required before GlintReach marks any publication as published.
GlintReach::Publishers::Result = Data.define(:external_post_id, :external_post_url, :metadata)
