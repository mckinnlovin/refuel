/* pump menu, progress card, prompt and hud */
(() => {
    'use strict';

    const RESOURCE = typeof GetParentResourceName === 'function' ? GetParentResourceName() : 'refuel';
    const RING_LENGTH = 326.73;

    const state = {
        panelOpen: false,
        tab: 'vehicle',
        data: null,
        refueling: false,
        pouring: false,
        amounts: { vehicle: null, can: null },
        progressTimer: null,
        progressKind: null,
    };

    const $ = (id) => document.getElementById(id);

    const el = {
        hud: $('hud'),
        hudLabel: $('hud-label'),
        hudSpeed: $('hud-speed'),
        hudUnit: $('hud-unit'),
        hudBar: $('hud-bar'),
        hudPercent: $('hud-percent'),
        hudLitres: $('hud-litres'),

        prompt: $('prompt'),
        promptKey: $('prompt-key'),
        promptText: $('prompt-text'),
        promptSub: $('prompt-sub'),

        panelLayer: $('panel-layer'),
        panel: $('panel'),
        brand: $('brand'),
        station: $('station'),
        closeBtn: $('close-btn'),
        tabs: $('tabs'),
        tabVehicle: $('tab-vehicle'),
        tabCan: $('tab-can'),

        fuelCard: $('fuel-card'),
        ringFill: $('ring-fill'),
        fuelBig: $('fuel-big'),
        fuelEyebrow: $('fuel-eyebrow'),
        vehicleName: $('vehicle-name'),
        vehiclePlate: $('vehicle-plate'),
        litres: $('litres'),
        capacity: $('capacity'),

        amountCard: $('amount-card'),
        emptyCan: $('empty-can'),
        available: $('available'),
        presets: $('presets'),
        slider: $('amount-slider'),
        selectedLitres: $('selected-litres'),
        sliderMax: $('slider-max'),
        unitPrice: $('unit-price'),
        total: $('total'),
        error: $('error'),

        footNote: $('foot-note'),
        cancelBtn: $('cancel-btn'),
        startBtn: $('start-btn'),
        startLabel: $('start-label'),

        progressLayer: $('progress-layer'),
        progressCard: document.querySelector('.progress-card'),
        progressRing: $('progress-ring'),
        progressPercent: $('progress-percent'),
        progressKicker: $('progress-kicker'),
        progressTitle: $('progress-title'),
        progressSub: $('progress-sub'),
        progressBar: $('progress-bar'),
        progressAdded: $('progress-added'),
        progressTarget: $('progress-target'),
        progressHint: $('progress-hint'),
        progressCancel: $('progress-cancel'),
    };

    const clamp = (value, min, max) => Math.min(max, Math.max(min, value));

    const fmt = (value, places = 1) => Number(value || 0).toFixed(places);

    async function post(name, data = {}) {
        try {
            const response = await fetch('https://' + RESOURCE + '/' + name, {
                method: 'POST',
                headers: { 'Content-Type': 'application/json; charset=UTF-8' },
                body: JSON.stringify(data),
            });
            return await response.json();
        } catch (error) {
            return { ok: false, error: 'The pump did not respond.' };
        }
    }

    function setText(node, value) {
        if (node) node.textContent = value == null ? '' : String(value);
    }

    function setRing(svg, percent) {
        if (!svg) return;
        const safe = clamp(Number(percent) || 0, 0, 100);
        svg.style.strokeDashoffset = String(RING_LENGTH * (1 - safe / 100));
    }

    function toggleHidden(node, hidden) {
        if (node) node.classList.toggle('hidden', Boolean(hidden));
    }

    function showError(message) {
        if (!message) {
            el.error.textContent = '';
            el.error.classList.add('hidden');
            return;
        }
        el.error.textContent = message;
        el.error.classList.remove('hidden');
    }

    function activePreset(value, max) {
        el.presets.querySelectorAll('button').forEach((button) => {
            const preset = button.dataset.fill ? max : Number(button.dataset.amount);
            button.classList.toggle('active', Math.abs(preset - value) < 0.55);
            button.disabled = preset > max + 0.01;
        });
    }

    function currentMax() {
        if (!state.data) return 0;
        if (state.tab === 'vehicle') {
            const vehicle = state.data.vehicle;
            if (!vehicle) return 0;
            return Math.max(0, vehicle.capacity - vehicle.litres);
        }
        const can = state.data.can;
        if (!can || !can.owned) return 0;
        return Math.max(0, can.capacity - can.litres);
    }

    function syncAmount() {
        const max = Math.round(currentMax() * 10) / 10;
        const maxSafe = Math.max(0, max);
        const fallback = Math.min(20, maxSafe);
        let amount = state.amounts[state.tab];

        if (amount == null) amount = fallback;
        amount = Math.round(clamp(Number(amount) || 0, 0, maxSafe) * 10) / 10;
        if (amount <= 0 && maxSafe > 0) amount = Math.min(1, maxSafe);

        state.amounts[state.tab] = amount;

        el.slider.max = String(Math.max(1, maxSafe));
        el.slider.value = String(clamp(amount, 1, Math.max(1, maxSafe)));
        el.slider.disabled = maxSafe < 0.5;
        setText(el.selectedLitres, fmt(amount, 1) + ' L');
        setText(el.sliderMax, fmt(maxSafe, 1) + ' L');
        setText(el.available, fmt(maxSafe, 1) + ' L available');
        activePreset(amount, maxSafe);

        setText(el.unitPrice, 'Unleaded 95');
        setText(el.total, 'Complimentary');

        return maxSafe;
    }

    function renderVehicleTab() {
        const data = state.data;
        const vehicle = data && data.vehicle;
        if (!vehicle) return;

        toggleHidden(el.fuelCard, false);
        setText(el.fuelEyebrow, 'VEHICLE');
        setText(el.vehicleName, vehicle.label || 'Vehicle');
        setText(el.vehiclePlate, vehicle.plate || '—');
        setText(el.fuelBig, String(Math.round(vehicle.fuel || 0)));
        setText(el.litres, fmt(vehicle.litres, 1));
        setText(el.capacity, fmt(vehicle.capacity, 0));
        setRing(el.ringFill, vehicle.fuel);
        el.ringFill.ownerSVGElement.classList.toggle('low', vehicle.fuel <= 15);

        toggleHidden(el.amountCard, false);
        toggleHidden(el.emptyCan, true);

        const available = Math.max(0, vehicle.capacity - vehicle.litres);
        const engineOn = Boolean(data.engineOn);
        const full = available < 0.5;

        el.startLabel.textContent = 'Start refueling';
        el.startBtn.disabled = engineOn || full;

        if (engineOn) {
            showError('Turn the engine off before refueling.');
            setText(el.footNote, 'Engine on · fueling locked');
        } else if (full) {
            showError('');
            setText(el.footNote, 'Tank full · ready to go');
        } else {
            showError('');
            setText(el.footNote, 'Engine off · vehicle within reach');
        }

        syncAmount();
    }

    function renderCanTab() {
        const data = state.data;
        const can = data && data.can;
        if (!can) return;

        setText(el.fuelEyebrow, 'JERRY CAN');

        if (!can.owned) {
            toggleHidden(el.fuelCard, true);
            setText(el.vehicleName, 'No jerry can');
            setText(el.vehiclePlate, '—');
            setText(el.fuelBig, '0');
            setText(el.litres, '0.0');
            setText(el.capacity, fmt(can.capacity, 0));
            setRing(el.ringFill, 0);
            el.ringFill.ownerSVGElement.classList.remove('low');

            toggleHidden(el.amountCard, true);
            toggleHidden(el.emptyCan, false);
            showError('');
            setText(el.footNote, 'Complimentary 20 L can');
            el.startLabel.textContent = 'Take jerry can';
            el.startBtn.disabled = false;
            return;
        }

        toggleHidden(el.fuelCard, false);
        const percent = can.capacity > 0 ? (can.litres / can.capacity) * 100 : 0;
        setText(el.vehicleName, 'Jerry can');
        setText(el.vehiclePlate, '20 L steel can');
        setText(el.fuelBig, String(Math.round(percent)));
        setText(el.litres, fmt(can.litres, 1));
        setText(el.capacity, fmt(can.capacity, 0));
        setRing(el.ringFill, percent);
        el.ringFill.ownerSVGElement.classList.toggle('low', percent <= 15);

        toggleHidden(el.amountCard, false);
        toggleHidden(el.emptyCan, true);

        const available = Math.max(0, can.capacity - can.litres);
        const full = available < 0.5;

        el.startLabel.textContent = 'Fill jerry can';
        el.startBtn.disabled = full;
        showError('');
        setText(el.footNote, full ? 'Jerry can full' : 'Fill from this pump');

        syncAmount();
    }

    function renderPanel() {
        if (!state.data) return;

        setText(el.brand, state.data.brand || 'SAN ANDREAS FUEL');
        setText(el.station, state.data.station || 'Fuel Station');

        const hasVehicle = Boolean(state.data.vehicle);
        toggleHidden(el.tabVehicle, !hasVehicle);

        if (!hasVehicle && state.tab === 'vehicle') state.tab = 'can';
        if (state.tab !== 'can' && state.tab !== 'vehicle') state.tab = hasVehicle ? 'vehicle' : 'can';

        el.tabVehicle.classList.toggle('active', state.tab === 'vehicle');
        el.tabCan.classList.toggle('active', state.tab === 'can');

        if (state.tab === 'vehicle') {
            renderVehicleTab();
        } else {
            renderCanTab();
        }
    }

    function switchTab(tab) {
        if (tab === 'vehicle' && !state.data?.vehicle) return;
        state.tab = tab;
        renderPanel();
    }

    function showPanel(data) {
        state.data = data;
        state.panelOpen = true;
        state.refueling = false;
        state.pouring = false;
        state.tab = data.mode === 'can' || !data.vehicle ? 'can' : 'vehicle';
        state.amounts = { vehicle: null, can: null };
        clearTimeout(state.progressTimer);
        hideProgress();
        renderPanel();
        toggleHidden(el.panelLayer, false);
        toggleHidden(el.prompt, true);
        el.panelLayer.classList.remove('hidden');
    }

    function hidePanel() {
        state.panelOpen = false;
        toggleHidden(el.panelLayer, true);
        el.panel.classList.remove('hidden');
        hideProgress();
    }

    function showProgress(kind) {
        state.progressKind = kind;
        clearTimeout(state.progressTimer);
        el.progressCard.classList.remove('complete', 'cancelled');
        toggleHidden(el.panelLayer, true);
        toggleHidden(el.progressLayer, false);
        el.progressCancel.classList.toggle('hidden', kind === 'pour');
        setText(el.progressHint, kind === 'pour' ? 'E to cancel' : 'Cancel below to stop');
        el.progressCancel.disabled = false;
    }

    function hideProgress() {
        toggleHidden(el.progressLayer, true);
        toggleHidden(el.progressCancel, true);
        state.progressKind = null;
    }

    function setProgressRing(percent) {
        setRing(el.progressRing, percent);
        setText(el.progressPercent, String(Math.round(clamp(percent, 0, 100))));
        el.progressRing.ownerSVGElement.classList.toggle('low', percent <= 15);
    }

    function setProgressBar(ratio) {
        el.progressBar.style.width = String(clamp(ratio * 100, 0, 100)) + '%';
    }

    function startRefuelProgress(data) {
        state.refueling = true;
        state.pouring = false;
        state.tab = data.mode === 'can' ? 'can' : 'vehicle';

        showProgress(data.mode === 'can' ? 'can' : 'vehicle');
        el.progressCard.classList.remove('complete', 'cancelled');
        el.progressCard.classList.add('running');

        const isCan = data.mode === 'can';
        setText(el.progressKicker, isCan ? 'JERRY CAN' : 'REFUELING');
        setText(el.progressTitle, isCan ? 'Filling jerry can' : 'Refueling vehicle');
        setText(el.progressSub, isCan ? '20 L capacity' : (state.data?.vehicle?.label || 'Vehicle'));
        setProgressRing(isCan ? (data.startLitres / data.capacity) * 100 : (data.startLitres / data.capacity) * 100);
        setProgressBar(0);
        setText(el.progressAdded, '0.0');
        setText(el.progressTarget, fmt(data.target, 1) + ' L');
        setText(el.progressHint, 'Cancel below to stop');
        el.progressCancel.classList.remove('hidden');
        el.progressCancel.disabled = false;
    }

    function updateRefuelProgress(data) {
        const percent = data.capacity > 0 ? (data.litres / data.capacity) * 100 : 0;
        setProgressRing(percent);
        setProgressBar(data.target > 0 ? data.added / data.target : 1);
        setText(el.progressAdded, fmt(data.added, 1));
        setText(el.progressTarget, fmt(data.target, 1) + ' L');

        if (data.mode === 'can') {
            setText(el.progressSub, fmt(Math.max(0, data.capacity - data.litres), 1) + ' L remaining in can');
        } else {
            setText(el.progressSub, fmt(data.litres, 1) + ' / ' + fmt(data.capacity, 0) + ' L in tank');
        }
    }

    function finishRefuel(data) {
        const completed = Boolean(data && data.completed);
        state.refueling = false;
        el.progressCard.classList.toggle('complete', completed);
        el.progressCard.classList.toggle('cancelled', !completed);
        el.progressCard.classList.remove('running');
        el.progressCancel.classList.add('hidden');

        if (completed) {
            setText(el.progressTitle, data.mode === 'can' ? 'Jerry can full' : 'Refuel complete');
            setText(el.progressHint, 'Have a good drive');
            setProgressBar(1);
        } else {
            setText(el.progressTitle, 'Refuel stopped');
            setText(el.progressHint, data.reason || 'Cancelled');
        }

        state.progressTimer = setTimeout(() => {
            hideProgress();
        }, 1300);
    }

    function startPourProgress(data) {
        state.pouring = true;
        state.refueling = false;
        showProgress('pour');
        el.progressCard.classList.remove('complete', 'cancelled');
        el.progressCard.classList.add('running');
        setText(el.progressKicker, 'JERRY CAN');
        setText(el.progressTitle, 'Pouring fuel');
        setText(el.progressSub, data.subtitle || 'Vehicle');
        setProgressRing(data.fuel || 0);
        setProgressBar(0);
        setText(el.progressAdded, '0.0');
        setText(el.progressTarget, fmt(data.target, 1) + ' L');
        setText(el.progressHint, 'E to cancel');
        el.progressCancel.classList.add('hidden');
    }

    function updatePourProgress(data) {
        setProgressRing(data.fuel || 0);
        setProgressBar(data.target > 0 ? data.added / data.target : 1);
        setText(el.progressAdded, fmt(data.added, 1));
        setText(el.progressSub, fmt(data.canLitres, 1) + ' L left in can');
    }

    function finishPour(data) {
        const completed = Boolean(data && data.completed);
        state.pouring = false;
        el.progressCard.classList.toggle('complete', completed);
        el.progressCard.classList.toggle('cancelled', !completed);
        el.progressCard.classList.remove('running');
        setText(el.progressTitle, completed ? 'Pour complete' : 'Pour stopped');
        setText(el.progressHint, data.reason || (completed ? 'Fuel added' : 'Cancelled'));
        if (completed) setProgressBar(1);

        state.progressTimer = setTimeout(() => {
            hideProgress();
        }, 1300);
    }

    function updateHud(data) {
        if (!data || !data.visible) {
            toggleHidden(el.hud, true);
            return;
        }

        toggleHidden(el.hud, false);
        setText(el.hudLabel, 'FUEL');
        setText(el.hudSpeed, String(Math.round(data.speed || 0)));
        setText(el.hudUnit, String(data.unit || 'mph').toUpperCase());
        setText(el.hudPercent, String(Math.round(data.fuel || 0)) + '%');
        setText(el.hudLitres, fmt(data.litres, 1) + ' / ' + fmt(data.capacity, 0) + ' L');
        el.hudBar.style.width = String(clamp(data.fuel || 0, 0, 100)) + '%';
        el.hud.classList.toggle('low', Boolean(data.low));
    }

    function updatePrompt(data) {
        if (!data || !data.visible) {
            toggleHidden(el.prompt, true);
            return;
        }

        setText(el.promptKey, data.key || 'E');
        setText(el.promptText, data.text || 'Refuel vehicle');
        setText(el.promptSub, data.sub || '');
        toggleHidden(el.prompt, false);
    }

    function updateCan(can) {
        if (!state.data || !can) return;
        state.data.can = can;
        if (state.panelOpen) renderPanel();
    }

    async function startSelected() {
        if (!state.data) return;

        if (state.tab === 'can' && !state.data.can.owned) {
            const result = await post('takeCan');
            if (!result.ok) showError(result.error || 'Could not take the can.');
            return;
        }

        const amount = Number(state.amounts[state.tab] || 0);
        if (amount <= 0) {
            showError('Select how much fuel you want.');
            return;
        }

        el.startBtn.disabled = true;
        const result = await post('startRefuel', { mode: state.tab, litres: amount });
        if (!result.ok) {
            el.startBtn.disabled = false;
            showError(result.error || 'Could not start refueling.');
        }
    }

    function bindEvents() {
        el.tabs.addEventListener('click', (event) => {
            const button = event.target.closest('.tab');
            if (!button) return;
            switchTab(button.dataset.tab);
        });

        el.presets.addEventListener('click', (event) => {
            const button = event.target.closest('button');
            if (!button || button.disabled) return;
            const max = Math.round(currentMax() * 10) / 10;
            const amount = button.dataset.fill ? max : Number(button.dataset.amount);
            state.amounts[state.tab] = clamp(amount, 0, max);
            syncAmount();
        });

        el.slider.addEventListener('input', () => {
            const max = Math.round(currentMax() * 10) / 10;
            state.amounts[state.tab] = clamp(Number(el.slider.value) || 0, 0, max);
            syncAmount();
        });

        el.closeBtn.addEventListener('click', () => post('closePanel'));
        el.cancelBtn.addEventListener('click', () => post('closePanel'));
        el.startBtn.addEventListener('click', startSelected);
        el.progressCancel.addEventListener('click', () => post('cancelRefuel'));

        el.panelLayer.addEventListener('mousedown', (event) => {
            if (event.target === el.panelLayer) post('closePanel');
        });

        document.addEventListener('keydown', (event) => {
            if (event.key !== 'Escape') return;
            if (state.refueling) {
                post('cancelRefuel');
            } else if (state.panelOpen) {
                post('closePanel');
            }
        });
    }

    window.addEventListener('message', (event) => {
        const data = event.data;
        if (!data || !data.action) return;

        switch (data.action) {
            case 'panelOpen':
                showPanel(data.data || {});
                break;
            case 'panelClose':
            case 'forceClose':
                hidePanel();
                break;
            case 'refuelStarted':
                startRefuelProgress(data);
                break;
            case 'refuelProgress':
                updateRefuelProgress(data);
                break;
            case 'refuelFinished':
                finishRefuel(data);
                break;
            case 'pourStart':
                startPourProgress(data);
                break;
            case 'pourProgress':
                updatePourProgress(data);
                break;
            case 'pourEnd':
                finishPour(data);
                break;
            case 'prompt':
                updatePrompt(data);
                break;
            case 'hud':
                updateHud(data);
                break;
            case 'canUpdate':
                updateCan(data.can);
                break;
            default:
                break;
        }
    });

    bindEvents();
})();
