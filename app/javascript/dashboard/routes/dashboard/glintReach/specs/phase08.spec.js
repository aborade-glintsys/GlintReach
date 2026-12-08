import { mount, flushPromises } from '@vue/test-utils';
import { setActivePinia, createPinia } from 'pinia';
import { useGlintReachSocialAccountsStore } from 'dashboard/stores/glintReach/socialAccounts';
import WorkflowPanel from '../components/WorkflowPanel.vue';
import ScheduleDialog from '../components/ScheduleDialog.vue';

vi.mock('dashboard/composables', () => ({ useAlert: vi.fn() }));

const DialogStub = {
  name: 'Dialog',
  emits: ['confirm', 'close'],
  template: '<div><slot /></div>',
  methods: { open() {}, close() {} },
};
const global = {
  stubs: { Dialog: DialogStub },
  provide: { glintReachShell: { value: { timezone: 'UTC' } } },
};

const baseVariant = (overrides = {}) => ({
  id: 5,
  contentItemId: 3,
  platform: 'linkedin',
  status: 'failed',
  lockVersion: 4,
  editable: false,
  permissions: {
    edit: false,
    submit: false,
    withdraw: false,
    review: false,
    reopen: true,
    schedule: true,
    cancelSchedule: false,
    retryPublish: true,
  },
  ...overrides,
});

beforeEach(() => {
  setActivePinia(createPinia());
  vi.clearAllMocks();
});

describe('WorkflowPanel publication status and retry', () => {
  it('shows Published and external link only when externalPostId is confirmed', () => {
    const unconfirmed = mount(WorkflowPanel, {
      global,
      props: {
        variant: baseVariant({
          status: 'published',
          latestPublication: { status: 'published', externalPostId: null },
        }),
        campaignId: 7,
        runner: vi.fn(),
      },
    });
    expect(
      unconfirmed.find('[data-testid="publication-published"]').exists()
    ).toBe(false);

    const confirmed = mount(WorkflowPanel, {
      global,
      props: {
        variant: baseVariant({
          status: 'published',
          latestPublication: {
            status: 'published',
            externalPostId: 'urn:li:share:42',
            externalPostUrl:
              'https://www.linkedin.com/feed/update/urn%3Ali%3Ashare%3A42',
          },
        }),
        campaignId: 7,
        runner: vi.fn(),
      },
    });
    expect(
      confirmed.find('[data-testid="publication-published"]').exists()
    ).toBe(true);
    expect(
      confirmed
        .find('[data-testid="publication-external-link"]')
        .attributes('href')
    ).toBe('https://www.linkedin.com/feed/update/urn%3Ali%3Ashare%3A42');
  });

  it('retries a failed publication immediately and renders attempt history', async () => {
    const runner = vi
      .fn()
      .mockResolvedValue(baseVariant({ status: 'publishing' }));
    const wrapper = mount(WorkflowPanel, {
      global,
      props: {
        variant: baseVariant({
          latestPublication: {
            status: 'failed',
            errorMessage: 'Provider unavailable',
            attemptHistory: [
              {
                attempt: 1,
                startedAt: '2026-12-08T03:00:00Z',
                outcome: 'failed',
                errorMessage: 'Provider unavailable',
              },
            ],
          },
        }),
        campaignId: 7,
        runner,
      },
    });

    expect(wrapper.find('[data-testid="publication-failed"]').text()).toContain(
      'Provider unavailable'
    );
    await wrapper
      .find('[data-testid="toggle-attempt-history"]')
      .trigger('click');
    expect(wrapper.find('[data-testid="attempt-history-list"]').exists()).toBe(
      true
    );

    await wrapper
      .find('[data-testid="workflow-retry-publish"]')
      .trigger('click');
    await flushPromises();
    expect(runner).toHaveBeenCalledWith(
      { campaignId: 7, contentItemId: 3, variantId: 5 },
      'retry_publish',
      { lock_version: 4 }
    );
  });

  it('requires confirmation before retrying an ambiguous publication', async () => {
    const runner = vi
      .fn()
      .mockResolvedValue(baseVariant({ status: 'publishing' }));
    const wrapper = mount(WorkflowPanel, {
      global,
      props: {
        variant: baseVariant({
          latestPublication: {
            status: 'ambiguous',
            errorMessage: 'Timed out after sending.',
          },
        }),
        campaignId: 7,
        runner,
      },
    });

    expect(wrapper.find('[data-testid="publication-ambiguous"]').exists()).toBe(
      true
    );
    await wrapper
      .find('[data-testid="workflow-retry-publish"]')
      .trigger('click');
    expect(runner).not.toHaveBeenCalled();

    const dialogs = wrapper.findAllComponents(DialogStub);
    dialogs[0].vm.$emit('confirm');
    await flushPromises();
    expect(runner).toHaveBeenCalledWith(
      { campaignId: 7, contentItemId: 3, variantId: 5 },
      'retry_publish',
      { lock_version: 4, confirm_ambiguous: true }
    );
  });
});

describe('ScheduleDialog connected account selection', () => {
  it('shows connected accounts for the platform and emits socialAccountId', async () => {
    const store = useGlintReachSocialAccountsStore();
    store.accounts = [
      {
        id: 9,
        provider: 'linkedin',
        displayName: 'Ada Lovelace',
        status: 'connected',
      },
    ];
    const wrapper = mount(ScheduleDialog, {
      global,
      props: { platform: 'linkedin' },
    });
    wrapper.vm.open();
    await flushPromises();

    expect(
      wrapper.find('[data-testid="schedule-social-account"]').exists()
    ).toBe(true);
    await wrapper.find('[data-testid="schedule-date"]').setValue('2026-12-20');
    await wrapper.find('[data-testid="schedule-time"]').setValue('10:00');
    wrapper.findComponent(DialogStub).vm.$emit('confirm');

    expect(wrapper.emitted('submit')[0][0]).toEqual({
      date: '2026-12-20',
      time: '10:00',
      timezone: 'UTC',
      socialAccountId: 9,
    });
  });
});
