import { mount, flushPromises } from '@vue/test-utils';
import { setActivePinia, createPinia } from 'pinia';
import GlintReachAPI from 'dashboard/api/glintReach';
import GlintReachAnalyticsPage from '../pages/GlintReachAnalyticsPage.vue';

vi.mock('dashboard/api/glintReach', () => ({
  default: {
    getAnalytics: vi.fn(),
    exportAnalyticsCsv: vi.fn(),
    createOutcome: vi.fn(),
    getCampaigns: vi.fn().mockResolvedValue({
      data: { payload: [], meta: { count: 0, current_page: 1 } },
    }),
    getSocialProviders: vi.fn().mockResolvedValue({ data: { payload: [] } }),
    getSocialAccounts: vi.fn().mockResolvedValue({ data: { payload: [] } }),
  },
}));
vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const global = {
  provide: { glintReachShell: { value: { timezone: 'UTC' } } },
};

beforeEach(() => {
  setActivePinia(createPinia());
  vi.clearAllMocks();
});

describe('GlintReachAnalyticsPage', () => {
  it('distinguishes unavailable provider metrics from confirmed zero counts', async () => {
    GlintReachAPI.getAnalytics.mockResolvedValue({
      data: {
        meta: {
          from: '2026-05-01',
          to: '2026-05-31',
          timezone: 'UTC',
          roi_available: false,
        },
        social: {
          tracked_link_clicks: 0,
          published_posts: 1,
          impressions: null,
          reactions: null,
        },
        engagement: {
          attributed_conversations: 3,
          inbound_enquiries: 5,
          avg_first_response_seconds: null,
          resolved_conversations: 2,
          resolution_rate: 0.6667,
        },
        outcomes: {
          total: 1,
          qualified_lead: 1,
          demo_booked: 0,
          conversion: 0,
        },
        campaigns: { meta: { count: 0, current_page: 1 }, payload: [] },
        publications: { meta: { count: 0, current_page: 1 }, payload: [] },
      },
    });

    const wrapper = mount(GlintReachAnalyticsPage, { global });
    await flushPromises();

    expect(wrapper.find('[data-testid="metric-tracked-clicks"]').text()).toBe(
      '0'
    );
    expect(wrapper.find('[data-testid="metric-impressions"]').text()).toBe(
      'GLINT_REACH.ANALYTICS.UNAVAILABLE'
    );
    expect(
      wrapper.find('[data-testid="metric-avg-first-response"]').text()
    ).toBe('GLINT_REACH.ANALYTICS.UNAVAILABLE');
    expect(
      wrapper.find('[data-testid="metric-attributed-conversations"]').text()
    ).toBe('3');
    expect(wrapper.find('[data-testid="metric-total-outcomes"]').text()).toBe(
      '1'
    );
  });
});
