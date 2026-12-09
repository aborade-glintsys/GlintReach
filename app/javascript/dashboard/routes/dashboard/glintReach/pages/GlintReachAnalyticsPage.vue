<script setup>
import { ref, computed, inject, watch, onMounted } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Spinner from 'dashboard/components-next/spinner/Spinner.vue';
import Button from 'dashboard/components-next/button/Button.vue';
import GlintReachAPI from 'dashboard/api/glintReach';
import { toClient } from 'dashboard/stores/glintReach/helpers';
import { useGlintReachCampaignsStore } from 'dashboard/stores/glintReach/campaigns';
import { useGlintReachSocialAccountsStore } from 'dashboard/stores/glintReach/socialAccounts';
import {
  browserTimezone,
  timezoneOptions,
  todayIn,
  shiftAnchor,
} from '../helpers/calendar';

const { t } = useI18n();
const shell = inject('glintReachShell', ref(null));
const campaignsStore = useGlintReachCampaignsStore();
const socialStore = useGlintReachSocialAccountsStore();

const timezone = ref(shell.value?.timezone || browserTimezone());
const toDate = ref(todayIn(timezone.value));
const fromDate = ref(shiftAnchor('day', toDate.value, -29));
const campaignId = ref('');
const socialAccountId = ref('');
const page = ref(1);

const isLoading = ref(false);
const isExporting = ref(false);
const isRecordingOutcome = ref(false);
const loadError = ref('');
const report = ref(null);
const outcomeKind = ref('qualified_lead');
const outcomeNotes = ref('');

const zones = computed(() => timezoneOptions(timezone.value));
const OUTCOME_KINDS = ['qualified_lead', 'demo_booked', 'conversion'];

const displayMetric = value =>
  value === null || value === undefined
    ? t('GLINT_REACH.ANALYTICS.UNAVAILABLE')
    : String(value);

const displayDuration = seconds => {
  if (seconds === null || seconds === undefined) {
    return t('GLINT_REACH.ANALYTICS.UNAVAILABLE');
  }
  if (seconds < 60) return `${Math.round(seconds)}s`;
  return `${Math.round(seconds / 60)}m`;
};

const displayPercent = rate => {
  if (rate === null || rate === undefined) {
    return t('GLINT_REACH.ANALYTICS.UNAVAILABLE');
  }
  return `${Math.round(rate * 100)}%`;
};

const currentFilters = () => ({
  from: fromDate.value,
  to: toDate.value,
  timezone: timezone.value,
  campaignId: campaignId.value || undefined,
  socialAccountId: socialAccountId.value || undefined,
  page: page.value,
});

const load = async () => {
  isLoading.value = true;
  loadError.value = '';
  try {
    const { data } = await GlintReachAPI.getAnalytics(currentFilters());
    report.value = toClient(data);
  } catch (error) {
    report.value = null;
    loadError.value =
      error?.response?.data?.error ||
      error.message ||
      t('GLINT_REACH.ERRORS.LOAD_FAILED');
  } finally {
    isLoading.value = false;
  }
};

const exportCsv = async () => {
  isExporting.value = true;
  try {
    const { data } = await GlintReachAPI.exportAnalyticsCsv(currentFilters());
    const blob = new Blob([data], { type: 'text/csv;charset=utf-8;' });
    const url = URL.createObjectURL(blob);
    const link = document.createElement('a');
    link.href = url;
    link.download = `glintreach-analytics-${fromDate.value}-to-${toDate.value}.csv`;
    link.click();
    URL.revokeObjectURL(url);
  } catch {
    useAlert(t('GLINT_REACH.ANALYTICS.EXPORT_FAILED'));
  } finally {
    isExporting.value = false;
  }
};

const recordOutcome = async () => {
  if (!campaignId.value) return;
  isRecordingOutcome.value = true;
  try {
    await GlintReachAPI.createOutcome(campaignId.value, {
      kind: outcomeKind.value,
      notes: outcomeNotes.value.trim(),
    });
    outcomeNotes.value = '';
    useAlert(t('GLINT_REACH.ANALYTICS.OUTCOME_SAVED'));
    await load();
  } catch {
    useAlert(t('GLINT_REACH.ANALYTICS.OUTCOME_FAILED'));
  } finally {
    isRecordingOutcome.value = false;
  }
};

watch([fromDate, toDate, timezone, campaignId, socialAccountId, page], load, {
  immediate: true,
});

onMounted(() => {
  campaignsStore.fetchCampaigns({ page: 1 }).catch(() => {});
  if (!socialStore.hasLoaded) socialStore.fetchAll().catch(() => {});
});
</script>

<template>
  <section class="flex flex-col w-full max-w-6xl gap-6 px-6 py-10 mx-auto">
    <header class="flex flex-wrap items-start justify-between gap-4">
      <div class="flex flex-col gap-2">
        <span class="w-10 h-1 rounded-full bg-glint-reach" />
        <h1 class="mb-0 text-2xl font-semibold text-n-slate-12">
          {{ t('GLINT_REACH.MODULES.ANALYTICS.TITLE') }}
        </h1>
        <p class="mb-0 text-sm text-n-slate-11">
          {{ t('GLINT_REACH.ANALYTICS.DESCRIPTION') }}
        </p>
      </div>
      <Button
        size="sm"
        variant="faded"
        icon="i-lucide-download"
        data-testid="analytics-export-csv"
        :label="t('GLINT_REACH.ANALYTICS.EXPORT_CSV')"
        :is-loading="isExporting"
        @click="exportCsv"
      />
    </header>

    <div
      class="grid gap-3 p-4 border rounded-xl border-n-weak bg-n-solid-1 sm:grid-cols-2 lg:grid-cols-5"
      data-testid="analytics-filters"
    >
      <label class="flex flex-col gap-1 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.ANALYTICS.FROM') }}
        <input
          v-model="fromDate"
          type="date"
          class="!mb-0 text-sm"
          data-testid="analytics-from"
        />
      </label>
      <label class="flex flex-col gap-1 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.ANALYTICS.TO') }}
        <input
          v-model="toDate"
          type="date"
          class="!mb-0 text-sm"
          data-testid="analytics-to"
        />
      </label>
      <label class="flex flex-col gap-1 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.WORKFLOW.SCHEDULE.TIMEZONE') }}
        <select
          v-model="timezone"
          class="!mb-0 text-sm"
          data-testid="analytics-timezone"
        >
          <option v-for="zone in zones" :key="zone" :value="zone">
            {{ zone }}
          </option>
        </select>
      </label>
      <label class="flex flex-col gap-1 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.ANALYTICS.CAMPAIGN_FILTER') }}
        <select
          v-model="campaignId"
          class="!mb-0 text-sm"
          data-testid="analytics-campaign"
        >
          <option value="">
            {{ t('GLINT_REACH.ANALYTICS.ALL_CAMPAIGNS') }}
          </option>
          <option
            v-for="c in campaignsStore.records"
            :key="c.id"
            :value="String(c.id)"
          >
            {{ c.name }}
          </option>
        </select>
      </label>
      <label class="flex flex-col gap-1 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.ANALYTICS.ACCOUNT_FILTER') }}
        <select
          v-model="socialAccountId"
          class="!mb-0 text-sm"
          data-testid="analytics-account"
        >
          <option value="">
            {{ t('GLINT_REACH.ANALYTICS.ALL_ACCOUNTS') }}
          </option>
          <option
            v-for="acc in socialStore.accounts"
            :key="acc.id"
            :value="String(acc.id)"
          >
            {{ acc.displayName }}
          </option>
        </select>
      </label>
    </div>

    <p
      class="px-4 py-2.5 mb-0 text-xs rounded-lg bg-n-alpha-1 text-n-slate-11"
      data-testid="analytics-methodology"
    >
      {{ t('GLINT_REACH.ANALYTICS.METHODOLOGY') }}
    </p>

    <div v-if="isLoading && !report" class="flex justify-center py-12">
      <Spinner />
    </div>
    <div
      v-else-if="loadError"
      class="flex items-center gap-2 text-sm text-n-ruby-11"
      role="alert"
    >
      {{ loadError }}
      <Button
        size="xs"
        variant="ghost"
        :label="t('GLINT_REACH.FORM.RETRY')"
        @click="load"
      />
    </div>
    <template v-else-if="report">
      <section class="flex flex-col gap-2" data-testid="group-social">
        <h2 class="mb-0 text-base font-medium text-n-slate-12">
          {{ t('GLINT_REACH.ANALYTICS.GROUPS.SOCIAL') }}
        </h2>
        <dl class="grid grid-cols-2 gap-3 m-0 sm:grid-cols-4">
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.TRACKED_CLICKS') }}
            </dt>
            <dd
              class="m-0 text-xl font-semibold text-n-slate-12"
              data-testid="metric-tracked-clicks"
            >
              {{ displayMetric(report.social.trackedLinkClicks) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.PUBLISHED_POSTS') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayMetric(report.social.publishedPosts) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.IMPRESSIONS') }}
            </dt>
            <dd
              class="m-0 text-xl font-semibold text-n-slate-12"
              data-testid="metric-impressions"
            >
              {{ displayMetric(report.social.impressions) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.REACTIONS') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayMetric(report.social.reactions) }}
            </dd>
          </div>
        </dl>
      </section>

      <section class="flex flex-col gap-2" data-testid="group-engagement">
        <h2 class="mb-0 text-base font-medium text-n-slate-12">
          {{ t('GLINT_REACH.ANALYTICS.GROUPS.ENGAGEMENT') }}
        </h2>
        <dl class="grid grid-cols-2 gap-3 m-0 sm:grid-cols-4">
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.ATTRIBUTED_CONVERSATIONS') }}
            </dt>
            <dd
              class="m-0 text-xl font-semibold text-n-slate-12"
              data-testid="metric-attributed-conversations"
            >
              {{ displayMetric(report.engagement.attributedConversations) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.INBOUND_ENQUIRIES') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayMetric(report.engagement.inboundEnquiries) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.AVG_FIRST_RESPONSE') }}
            </dt>
            <dd
              class="m-0 text-xl font-semibold text-n-slate-12"
              data-testid="metric-avg-first-response"
            >
              {{ displayDuration(report.engagement.avgFirstResponseSeconds) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.RESOLUTION_RATE') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayPercent(report.engagement.resolutionRate) }}
            </dd>
          </div>
        </dl>
      </section>

      <section class="flex flex-col gap-3" data-testid="group-outcomes">
        <h2 class="mb-0 text-base font-medium text-n-slate-12">
          {{ t('GLINT_REACH.ANALYTICS.GROUPS.OUTCOMES') }}
        </h2>
        <dl class="grid grid-cols-2 gap-3 m-0 sm:grid-cols-4">
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.TOTAL_OUTCOMES') }}
            </dt>
            <dd
              class="m-0 text-xl font-semibold text-n-slate-12"
              data-testid="metric-total-outcomes"
            >
              {{ displayMetric(report.outcomes.total) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.QUALIFIED_LEAD') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayMetric(report.outcomes.qualifiedLead) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.DEMO_BOOKED') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayMetric(report.outcomes.demoBooked) }}
            </dd>
          </div>
          <div class="p-3 border rounded-xl border-n-weak bg-n-solid-1">
            <dt class="text-xs text-n-slate-11">
              {{ t('GLINT_REACH.ANALYTICS.METRICS.CONVERSION') }}
            </dt>
            <dd class="m-0 text-xl font-semibold text-n-slate-12">
              {{ displayMetric(report.outcomes.conversion) }}
            </dd>
          </div>
        </dl>

        <form
          v-if="campaignId"
          class="flex flex-wrap items-end gap-2 p-3 border rounded-xl border-n-weak bg-n-solid-1"
          data-testid="record-outcome-form"
          @submit.prevent="recordOutcome"
        >
          <label class="flex flex-col gap-1 text-xs text-n-slate-11">
            {{ t('GLINT_REACH.ANALYTICS.OUTCOME_KIND') }}
            <select v-model="outcomeKind" class="!mb-0 text-sm">
              <option v-for="kind in OUTCOME_KINDS" :key="kind" :value="kind">
                {{ t(`GLINT_REACH.ANALYTICS.METRICS.${kind.toUpperCase()}`) }}
              </option>
            </select>
          </label>
          <label class="flex flex-col flex-1 gap-1 text-xs text-n-slate-11">
            {{ t('GLINT_REACH.ANALYTICS.OUTCOME_NOTES') }}
            <input
              v-model="outcomeNotes"
              type="text"
              maxlength="1000"
              class="!mb-0 text-sm"
            />
          </label>
          <Button
            type="submit"
            size="sm"
            variant="faded"
            :label="t('GLINT_REACH.ANALYTICS.RECORD_OUTCOME')"
            :is-loading="isRecordingOutcome"
          />
        </form>
      </section>

      <section class="flex flex-col gap-2">
        <h2 class="mb-0 text-base font-medium text-n-slate-12">
          {{ t('GLINT_REACH.ANALYTICS.CAMPAIGNS_TITLE') }}
        </h2>
        <p
          v-if="!report.campaigns.payload.length"
          class="mb-0 text-sm text-n-slate-11"
        >
          {{ t('GLINT_REACH.ANALYTICS.EMPTY_CAMPAIGNS') }}
        </p>
        <div v-else class="overflow-x-auto border rounded-xl border-n-weak">
          <table class="w-full text-sm">
            <thead
              class="text-xs ltr:text-left rtl:text-right text-n-slate-11 bg-n-alpha-1"
            >
              <tr>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.CAMPAIGN') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.TRACKED_CLICKS') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.CONVERSATIONS') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.OUTCOMES') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.IMPRESSIONS') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="row in report.campaigns.payload"
                :key="row.id"
                class="border-t border-n-weak"
              >
                <td class="px-3 py-2 font-medium text-n-slate-12">
                  {{ row.name }}
                </td>
                <td class="px-3 py-2 text-n-slate-12">
                  {{ displayMetric(row.trackedLinkClicks) }}
                </td>
                <td class="px-3 py-2 text-n-slate-12">
                  {{ displayMetric(row.attributedConversations) }}
                </td>
                <td class="px-3 py-2 text-n-slate-12">
                  {{ displayMetric(row.outcomesCount) }}
                </td>
                <td class="px-3 py-2 text-n-slate-11">
                  {{ displayMetric(row.impressions) }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>

      <section class="flex flex-col gap-2">
        <h2 class="mb-0 text-base font-medium text-n-slate-12">
          {{ t('GLINT_REACH.ANALYTICS.PUBLICATIONS_TITLE') }}
        </h2>
        <p
          v-if="!report.publications.payload.length"
          class="mb-0 text-sm text-n-slate-11"
        >
          {{ t('GLINT_REACH.ANALYTICS.EMPTY_PUBLICATIONS') }}
        </p>
        <div v-else class="overflow-x-auto border rounded-xl border-n-weak">
          <table class="w-full text-sm">
            <thead
              class="text-xs ltr:text-left rtl:text-right text-n-slate-11 bg-n-alpha-1"
            >
              <tr>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.CONTENT') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.CHANNEL') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.CONVERSATIONS') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.IMPRESSIONS') }}
                </th>
                <th class="px-3 py-2">
                  {{ t('GLINT_REACH.ANALYTICS.COLUMNS.REACTIONS') }}
                </th>
              </tr>
            </thead>
            <tbody>
              <tr
                v-for="pub in report.publications.payload"
                :key="pub.id"
                class="border-t border-n-weak"
              >
                <td class="px-3 py-2 font-medium text-n-slate-12">
                  {{ pub.title }}
                </td>
                <td class="px-3 py-2 text-n-slate-12">{{ pub.platform }}</td>
                <td class="px-3 py-2 text-n-slate-12">
                  {{ displayMetric(pub.attributedConversations) }}
                </td>
                <td class="px-3 py-2 text-n-slate-11">
                  {{ displayMetric(pub.impressions) }}
                </td>
                <td class="px-3 py-2 text-n-slate-11">
                  {{ displayMetric(pub.reactions) }}
                </td>
              </tr>
            </tbody>
          </table>
        </div>
      </section>
    </template>
  </section>
</template>
