<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useRoute } from 'vue-router';
import GlintReachAPI from 'dashboard/api/glintReach';
import { toClient } from 'dashboard/stores/glintReach/helpers';

const props = defineProps({
  campaignId: { type: Number, required: true },
});

const { t } = useI18n();
const route = useRoute();
const records = ref([]);
const sourceFilter = ref('');
const SOURCES = [
  'tracked_link',
  'referral_param',
  'utm_parameter',
  'verified_webhook',
];

const load = async () => {
  try {
    const { data } = await GlintReachAPI.getAttributions({
      campaignId: props.campaignId,
      source: sourceFilter.value,
    });
    records.value = toClient(data.payload);
  } catch {
    records.value = [];
  }
};

watch([() => props.campaignId, sourceFilter], load, { immediate: true });
</script>

<template>
  <section
    class="flex flex-col gap-3 p-4 border rounded-xl border-n-weak bg-n-solid-1"
    data-testid="campaign-attributions-panel"
  >
    <div class="flex flex-wrap items-center justify-between gap-2">
      <h2 class="mb-0 text-base font-medium text-n-slate-12">
        {{ t('GLINT_REACH.ATTRIBUTION.ENQUIRIES_TITLE') }}
      </h2>
      <select
        v-model="sourceFilter"
        class="!mb-0 !w-44 text-xs"
        data-testid="attribution-source-filter"
      >
        <option value="">{{ t('GLINT_REACH.ATTRIBUTION.ALL_SOURCES') }}</option>
        <option v-for="source in SOURCES" :key="source" :value="source">
          {{ t(`GLINT_REACH.ATTRIBUTION.SOURCES.${source.toUpperCase()}`) }}
        </option>
      </select>
    </div>

    <p v-if="!records.length" class="mb-0 text-xs text-n-slate-11">
      {{ t('GLINT_REACH.ATTRIBUTION.ENQUIRIES_EMPTY') }}
    </p>
    <ul v-else class="flex flex-col gap-2 m-0">
      <li
        v-for="record in records"
        :key="record.id"
        class="flex flex-wrap items-center justify-between gap-2 p-2 text-xs rounded-lg bg-n-alpha-1"
      >
        <div class="flex flex-col">
          <span class="font-medium text-n-slate-12">
            {{
              record.conversation.contactName ||
              `#${record.conversation.displayId}`
            }}
          </span>
          <span class="text-n-slate-11">
            {{
              t(
                `GLINT_REACH.ATTRIBUTION.SOURCES.${record.source.toUpperCase()}`
              )
            }}
            ·
            {{
              t(
                `GLINT_REACH.ATTRIBUTION.CONFIDENCES.${record.confidence.toUpperCase()}`
              )
            }}
          </span>
        </div>
        <router-link
          :to="`/app/accounts/${route.params.accountId}/conversations/${record.conversation.displayId}`"
          class="font-medium text-glint-reach hover:underline"
        >
          {{
            t('GLINT_REACH.ATTRIBUTION.OPEN_CONVERSATION', {
              id: record.conversation.displayId,
            })
          }}
        </router-link>
      </li>
    </ul>
  </section>
</template>
