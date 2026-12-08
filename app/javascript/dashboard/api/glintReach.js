/* global axios */
import ApiClient from './ApiClient';

const analyticsParams = ({
  from,
  to,
  timezone,
  campaignId,
  socialAccountId,
  page,
} = {}) => {
  const params = {};
  if (from) params.from = from;
  if (to) params.to = to;
  if (timezone) params.timezone = timezone;
  if (campaignId) params.campaign_id = campaignId;
  if (socialAccountId) params.social_account_id = socialAccountId;
  if (page) params.page = page;
  return params;
};

const assetFormData = ({ file, altText } = {}) => {
  const formData = new FormData();
  if (file) formData.append('file', file);
  if (altText !== undefined) formData.append('alt_text', altText);
  return formData;
};

class GlintReachAPI extends ApiClient {
  constructor() {
    super('glint_reach', { accountScoped: true });
  }

  getShell() {
    return axios.get(`${this.url}/shell`);
  }

  getBrandProfile() {
    return axios.get(`${this.url}/brand_profile`);
  }

  saveBrandProfile(brandProfile) {
    return axios.put(`${this.url}/brand_profile`, {
      brand_profile: brandProfile,
    });
  }

  getCampaigns({ page = 1, status = '', search = '' } = {}) {
    const params = { page };
    if (status) params.status = status;
    if (search) params.search = search;
    return axios.get(`${this.url}/campaigns`, { params });
  }

  getCampaign(id) {
    return axios.get(`${this.url}/campaigns/${id}`);
  }

  createCampaign(campaign) {
    return axios.post(`${this.url}/campaigns`, { campaign });
  }

  updateCampaign(id, campaign) {
    return axios.patch(`${this.url}/campaigns/${id}`, { campaign });
  }

  getGenerations(campaignId) {
    return axios.get(`${this.url}/campaigns/${campaignId}/generations`);
  }

  getGeneration(id) {
    return axios.get(`${this.url}/generations/${id}`);
  }

  createGeneration(campaignId, generation) {
    return axios.post(`${this.url}/campaigns/${campaignId}/generations`, {
      generation,
    });
  }

  getAssets(campaignId, { page = 1 } = {}) {
    return axios.get(`${this.url}/campaigns/${campaignId}/assets`, {
      params: { page },
    });
  }

  uploadAsset(campaignId, attributes) {
    return axios.post(
      `${this.url}/campaigns/${campaignId}/assets`,
      assetFormData(attributes)
    );
  }

  updateAsset(campaignId, id, attributes) {
    return axios.patch(
      `${this.url}/campaigns/${campaignId}/assets/${id}`,
      assetFormData(attributes)
    );
  }

  deleteAsset(campaignId, id) {
    return axios.delete(`${this.url}/campaigns/${campaignId}/assets/${id}`);
  }

  // action: submit | withdraw | review | reopen | schedule | cancel_schedule
  variantWorkflow(target, action, params = {}) {
    const { campaignId, contentItemId, variantId } = target;
    return axios.post(
      `${this.variantUrl(campaignId, contentItemId, variantId)}/${action}`,
      params
    );
  }

  getVariantApprovals({ campaignId, contentItemId, variantId }) {
    return axios.get(
      `${this.variantUrl(campaignId, contentItemId, variantId)}/approvals`
    );
  }

  getVariantPublications({ campaignId, contentItemId, variantId }) {
    return axios.get(
      `${this.variantUrl(campaignId, contentItemId, variantId)}/publications`
    );
  }

  getCalendar({ from, to, timezone, status = [], campaignId } = {}) {
    const params = { from, to, timezone };
    if (status.length) params.status = status;
    if (campaignId) params.campaign_id = campaignId;
    return axios.get(`${this.url}/calendar`, { params });
  }

  getApprovals({ page = 1 } = {}) {
    return axios.get(`${this.url}/approvals`, { params: { page } });
  }

  getSocialProviders() {
    return axios.get(`${this.url}/social_providers`);
  }

  getSocialAccounts() {
    return axios.get(`${this.url}/social_accounts`);
  }

  authorizeSocialAccount(provider) {
    return axios.post(`${this.url}/social_accounts/authorize`, { provider });
  }

  disconnectSocialAccount(id) {
    return axios.delete(`${this.url}/social_accounts/${id}`);
  }

  updateSocialConversationSync(id, { enabled, inboxId } = {}) {
    const payload = { enabled };
    if (inboxId) payload.inbox_id = inboxId;
    return axios.patch(
      `${this.url}/social_accounts/${id}/conversation_sync`,
      payload
    );
  }

  syncSocialInteractions(id) {
    return axios.post(`${this.url}/social_accounts/${id}/sync_interactions`);
  }

  getConversationAttribution(displayId) {
    return axios.get(`${this.url}/conversations/${displayId}/attribution`);
  }

  getTrackingLinks(campaignId) {
    return axios.get(`${this.url}/campaigns/${campaignId}/tracking_links`);
  }

  createTrackingLink(campaignId, trackingLink) {
    return axios.post(`${this.url}/campaigns/${campaignId}/tracking_links`, {
      tracking_link: trackingLink,
    });
  }

  deleteTrackingLink(campaignId, id) {
    return axios.delete(
      `${this.url}/campaigns/${campaignId}/tracking_links/${id}`
    );
  }

  getAttributions({ campaignId, source, confidence, page = 1 } = {}) {
    const params = { page };
    if (campaignId) params.campaign_id = campaignId;
    if (source) params.source = source;
    if (confidence) params.confidence = confidence;
    return axios.get(`${this.url}/attributions`, { params });
  }

  getAnalytics(filters = {}) {
    return axios.get(`${this.url}/analytics`, {
      params: analyticsParams(filters),
    });
  }

  exportAnalyticsCsv(filters = {}) {
    return axios.get(`${this.url}/analytics/export`, {
      params: analyticsParams(filters),
      responseType: 'blob',
    });
  }

  getOutcomes(campaignId) {
    return axios.get(`${this.url}/campaigns/${campaignId}/outcomes`);
  }

  createOutcome(campaignId, outcome) {
    return axios.post(`${this.url}/campaigns/${campaignId}/outcomes`, {
      outcome,
    });
  }

  setVariantAssets({ campaignId, contentItemId, variantId }, assetIds) {
    return axios.put(
      `${this.variantUrl(campaignId, contentItemId, variantId)}/assets`,
      { asset_ids: assetIds }
    );
  }

  variantUrl(campaignId, contentItemId, variantId) {
    return `${this.url}/campaigns/${campaignId}/content_items/${contentItemId}/variants/${variantId}`;
  }

  updateVariant({ campaignId, contentItemId, variantId }, variant) {
    return axios.patch(this.variantUrl(campaignId, contentItemId, variantId), {
      variant,
    });
  }

  transitionVariant({ campaignId, contentItemId, variantId }, status) {
    return axios.post(
      `${this.variantUrl(campaignId, contentItemId, variantId)}/transition`,
      { status }
    );
  }
}

export default new GlintReachAPI();
