<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import GlintReachAPI from 'dashboard/api/glintReach';
import { toClient } from 'dashboard/stores/glintReach/helpers';

// Read-only campaign attribution context for the open Chatwoot conversation.
// Visible to authorized agents & admins when glint_reach is enabled; only
// administrators see the navigation link to the campaign studio.
const props = defineProps({
  conversationId: { type: [Number, String], required: true },
});

const { t } = useI18n();
const isLoading = ref(false);
const loadError = ref('');
const attribution = ref(null);
const canOpenCampaign = ref(false);

const fetchAttribution = async () => {
  if (!props.conversationId) return;
  isLoading.value = true;
  loadError.value = '';
  try {
    const { data } = await GlintReachAPI.getConversationAttribution(
      props.conversationId
    );
    const parsed = toClient(data);
    attribution.value = parsed.attribution;
    canOpenCampaign.value = Boolean(parsed.canOpenCampaign);
  } catch (error) {
    attribution.value = null;
    loadError.value = error.message || t('GLINT_REACH.ERRORS.LOAD_FAILED');
  } finally {
    isLoading.value = false;
  }
};

watch(() => props.conversationId, fetchAttribution, { immediate: true });
</script>

<template>
  <div
    class="flex flex-col gap-2 text-xs"
    data-testid="glint-reach-attribution"
  >
    <div v-if="isLoading" class="flex justify-center py-3">
      <Spinner />
    </div>
    <p v-else-if="loadError" class="mb-0 text-n-ruby-11" role="alert">
      {{ loadError }}
    </p>
    <p
      v-else-if="!attribution"
      class="mb-0 text-n-slate-11"
      data-testid="attribution-empty"
    >
      {{ t('GLINT_REACH.ATTRIBUTION.EMPTY') }}
    </p>
    <dl
      v-else
      class="flex flex-col gap-1.5 m-0"
      data-testid="attribution-details"
    >
      <div class="flex items-center justify-between gap-2">
        <dt class="text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.CAMPAIGN') }}
        </dt>
        <dd class="m-0 font-medium text-n-slate-12 truncate">
          {{ attribution.campaign.name }}
        </dd>
      </div>
      <div class="flex items-center justify-between gap-2">
        <dt class="text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.SOURCE') }}
        </dt>
        <dd class="m-0 text-n-slate-12">
          {{
            t(
              `GLINT_REACH.ATTRIBUTION.SOURCES.${attribution.source.toUpperCase()}`
            )
          }}
        </dd>
      </div>
      <div class="flex items-center justify-between gap-2">
        <dt class="text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.CONFIDENCE') }}
        </dt>
        <dd class="m-0">
          <span
            class="px-1.5 py-0.5 rounded-full"
            :class="
              attribution.confidence === 'high'
                ? 'bg-n-teal-3 text-n-teal-11'
                : 'bg-n-amber-3 text-n-amber-11'
            "
          >
            {{
              t(
                `GLINT_REACH.ATTRIBUTION.CONFIDENCES.${attribution.confidence.toUpperCase()}`
              )
            }}
          </span>
        </dd>
      </div>
      <div
        v-if="attribution.platform"
        class="flex items-center justify-between gap-2"
      >
        <dt class="text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.CHANNEL') }}
        </dt>
        <dd class="m-0 text-n-slate-12">{{ attribution.platform }}</dd>
      </div>
      <router-link
        v-if="canOpenCampaign"
        :to="{
          name: 'glint_reach_content_studio_campaign',
          params: { campaignId: attribution.campaign.id },
        }"
        class="mt-1 font-medium text-glint-reach hover:underline w-fit"
        data-testid="attribution-open-campaign"
      >
        {{ t('GLINT_REACH.ATTRIBUTION.OPEN_CAMPAIGN') }}
      </router-link>
    </dl>
  </div>
</template>
