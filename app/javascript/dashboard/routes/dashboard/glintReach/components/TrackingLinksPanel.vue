<script setup>
import { ref, watch } from 'vue';
import { useI18n } from 'vue-i18n';
import { useAlert } from 'dashboard/composables';
import Button from 'dashboard/components-next/button/Button.vue';
import GlintReachAPI from 'dashboard/api/glintReach';
import { toClient, toServer } from 'dashboard/stores/glintReach/helpers';

const props = defineProps({
  campaignId: { type: Number, required: true },
  canEdit: { type: Boolean, default: false },
});

const { t } = useI18n();
const links = ref([]);
const isSaving = ref(false);
const errorMessage = ref('');
const destinationUrl = ref('');
const utmSource = ref('linkedin');
const utmMedium = ref('social');
const utmCampaign = ref('');

const load = async () => {
  try {
    const { data } = await GlintReachAPI.getTrackingLinks(props.campaignId);
    links.value = toClient(data.payload);
  } catch {
    links.value = [];
  }
};

const createLink = async () => {
  errorMessage.value = '';
  if (!destinationUrl.value.trim()) return;
  isSaving.value = true;
  try {
    const { data } = await GlintReachAPI.createTrackingLink(
      props.campaignId,
      toServer({
        destinationUrl: destinationUrl.value.trim(),
        utmSource: utmSource.value.trim(),
        utmMedium: utmMedium.value.trim(),
        utmCampaign: utmCampaign.value.trim(),
      })
    );
    links.value.unshift(toClient(data));
    destinationUrl.value = '';
    utmCampaign.value = '';
    useAlert(t('GLINT_REACH.ATTRIBUTION.LINK_CREATED'));
  } catch (error) {
    errorMessage.value =
      error?.response?.data?.message || t('GLINT_REACH.ERRORS.SAVE_FAILED');
  } finally {
    isSaving.value = false;
  }
};

const copy = async url => {
  await navigator.clipboard?.writeText(url);
  useAlert(t('GLINT_REACH.ATTRIBUTION.LINK_COPIED'));
};

const remove = async id => {
  try {
    await GlintReachAPI.deleteTrackingLink(props.campaignId, id);
    links.value = links.value.filter(item => item.id !== id);
    useAlert(t('GLINT_REACH.ATTRIBUTION.LINK_REMOVED'));
  } catch {
    useAlert(t('GLINT_REACH.ERRORS.SAVE_FAILED'));
  }
};

watch(() => props.campaignId, load, { immediate: true });
</script>

<template>
  <section
    class="flex flex-col gap-3 p-4 border rounded-xl border-n-weak bg-n-solid-1"
    data-testid="tracking-links-panel"
  >
    <header class="flex flex-col gap-0.5">
      <h2 class="mb-0 text-base font-medium text-n-slate-12">
        {{ t('GLINT_REACH.ATTRIBUTION.LINKS_TITLE') }}
      </h2>
      <p class="mb-0 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.ATTRIBUTION.LINKS_HINT') }}
      </p>
    </header>

    <form
      v-if="canEdit"
      class="flex flex-col gap-2"
      @submit.prevent="createLink"
    >
      <label class="flex flex-col gap-1 text-xs text-n-slate-11">
        {{ t('GLINT_REACH.ATTRIBUTION.DESTINATION_URL') }}
        <input
          v-model="destinationUrl"
          type="url"
          required
          :placeholder="t('GLINT_REACH.ATTRIBUTION.DESTINATION_PLACEHOLDER')"
          class="!mb-0 text-sm"
          data-testid="tracking-link-url"
        />
      </label>
      <div class="grid grid-cols-3 gap-2">
        <label class="flex flex-col gap-1 text-xs text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.UTM_SOURCE') }}
          <input v-model="utmSource" type="text" class="!mb-0 text-xs" />
        </label>
        <label class="flex flex-col gap-1 text-xs text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.UTM_MEDIUM') }}
          <input v-model="utmMedium" type="text" class="!mb-0 text-xs" />
        </label>
        <label class="flex flex-col gap-1 text-xs text-n-slate-11">
          {{ t('GLINT_REACH.ATTRIBUTION.UTM_CAMPAIGN') }}
          <input v-model="utmCampaign" type="text" class="!mb-0 text-xs" />
        </label>
      </div>
      <p v-if="errorMessage" class="mb-0 text-xs text-n-ruby-11" role="alert">
        {{ errorMessage }}
      </p>
      <Button
        type="submit"
        size="xs"
        variant="faded"
        icon="i-lucide-link-2"
        class="w-fit"
        data-testid="create-tracking-link"
        :label="t('GLINT_REACH.ATTRIBUTION.CREATE_LINK')"
        :is-loading="isSaving"
      />
    </form>

    <p v-if="!links.length" class="mb-0 text-xs text-n-slate-11">
      {{ t('GLINT_REACH.ATTRIBUTION.LINKS_EMPTY') }}
    </p>
    <ul v-else class="flex flex-col gap-2 m-0">
      <li
        v-for="link in links"
        :key="link.id"
        class="flex flex-wrap items-center justify-between gap-2 p-2 text-xs rounded-lg bg-n-alpha-1"
      >
        <div class="flex flex-col min-w-0 flex-1">
          <span class="font-mono truncate text-n-slate-12">{{
            link.shortUrl
          }}</span>
          <span class="truncate text-n-slate-11">
            {{ link.destinationUrl }} ·
            {{
              t('GLINT_REACH.ATTRIBUTION.CLICKS', { count: link.clickCount })
            }}
          </span>
        </div>
        <div class="flex gap-1">
          <Button
            size="xs"
            variant="ghost"
            :label="t('GLINT_REACH.ATTRIBUTION.COPY')"
            @click="copy(link.shortUrl)"
          />
          <Button
            v-if="canEdit"
            size="xs"
            variant="ghost"
            color="ruby"
            icon="i-lucide-trash-2"
            :aria-label="
              t('GLINT_REACH.FORM.REMOVE_ITEM', { item: link.token })
            "
            @click="remove(link.id)"
          />
        </div>
      </li>
    </ul>
  </section>
</template>
