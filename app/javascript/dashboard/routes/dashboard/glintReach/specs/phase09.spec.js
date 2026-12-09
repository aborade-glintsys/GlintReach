import { mount, flushPromises } from '@vue/test-utils';
import GlintReachAPI from 'dashboard/api/glintReach';
import GlintReachAttributionPanel from 'dashboard/components/widgets/conversation/GlintReachAttributionPanel.vue';
import TrackingLinksPanel from '../components/TrackingLinksPanel.vue';

vi.mock('dashboard/api/glintReach', () => ({
  default: {
    getConversationAttribution: vi.fn(),
    getTrackingLinks: vi.fn(),
    createTrackingLink: vi.fn(),
    deleteTrackingLink: vi.fn(),
  },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const global = { stubs: { 'router-link': { template: '<a><slot /></a>' } } };

beforeEach(() => vi.clearAllMocks());

describe('GlintReachAttributionPanel', () => {
  it('shows empty state when conversation has no attribution', async () => {
    GlintReachAPI.getConversationAttribution.mockResolvedValue({
      data: { attribution: null, can_open_campaign: false },
    });
    const wrapper = mount(GlintReachAttributionPanel, {
      global,
      props: { conversationId: 42 },
    });
    await flushPromises();

    expect(wrapper.find('[data-testid="attribution-empty"]').exists()).toBe(
      true
    );
  });

  it('displays campaign context for agents without admin link, and shows link for admins', async () => {
    const attribution = {
      id: 1,
      source: 'tracked_link',
      confidence: 'high',
      platform: 'linkedin',
      campaign: {
        id: 7,
        name: 'Spring Launch',
        objective: 'leads',
        status: 'active',
      },
    };
    GlintReachAPI.getConversationAttribution.mockResolvedValueOnce({
      data: { attribution, can_open_campaign: false },
    });
    const agentView = mount(GlintReachAttributionPanel, {
      global,
      props: { conversationId: 42 },
    });
    await flushPromises();
    expect(
      agentView.find('[data-testid="attribution-details"]').text()
    ).toContain('Spring Launch');
    expect(
      agentView.find('[data-testid="attribution-open-campaign"]').exists()
    ).toBe(false);

    GlintReachAPI.getConversationAttribution.mockResolvedValueOnce({
      data: { attribution, can_open_campaign: true },
    });
    const adminView = mount(GlintReachAttributionPanel, {
      global,
      props: { conversationId: 43 },
    });
    await flushPromises();
    expect(
      adminView.find('[data-testid="attribution-open-campaign"]').exists()
    ).toBe(true);
  });
});

describe('TrackingLinksPanel', () => {
  it('creates and displays a tracked link', async () => {
    GlintReachAPI.getTrackingLinks.mockResolvedValue({ data: { payload: [] } });
    GlintReachAPI.createTrackingLink.mockResolvedValue({
      data: {
        id: 3,
        token: 'abc123',
        short_url: 'https://app.example.com/glint_reach/l/abc123',
        destination_url: 'https://acme.example/offer',
        click_count: 0,
      },
    });
    const wrapper = mount(TrackingLinksPanel, {
      props: { campaignId: 7, canEdit: true },
    });
    await flushPromises();

    await wrapper
      .find('[data-testid="tracking-link-url"]')
      .setValue('https://acme.example/offer');
    await wrapper.find('form').trigger('submit');
    await flushPromises();

    expect(GlintReachAPI.createTrackingLink).toHaveBeenCalledWith(
      7,
      expect.objectContaining({ destination_url: 'https://acme.example/offer' })
    );
    expect(wrapper.text()).toContain(
      'https://app.example.com/glint_reach/l/abc123'
    );
  });
});
