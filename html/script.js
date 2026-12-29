'use strict';

(function () {
    const hudPill        = document.getElementById('cg-hud-pill');
    const hudVehicle     = document.getElementById('cg-hud-vehicle');
    const hudCount       = document.getElementById('cg-hud-count');
    const drawer         = document.getElementById('cg-drawer');
    const armedBadge     = document.getElementById('cg-armed-badge');
    const powerBtn       = document.getElementById('cg-power-btn');
    const powerLed       = document.getElementById('cg-power-led');
    const powerLbl       = document.getElementById('cg-power-lbl');
    const closeBtn       = document.getElementById('cg-close-btn');
    const loadedName     = document.getElementById('cg-loaded-name');
    const loadedModel    = document.getElementById('cg-loaded-model');
    const randomBtn      = document.getElementById('cg-random-btn');
    const searchInput    = document.getElementById('cg-search');
    const searchClear    = document.getElementById('cg-search-clear');
    const categoriesEl   = document.getElementById('cg-categories');
    const vehicleListEl  = document.getElementById('cg-vehicle-list');
    const speedSlider    = document.getElementById('cg-speed-slider');
    const speedVal       = document.getElementById('cg-speed-val');
    const resultMeta     = document.getElementById('cg-result-meta');
    const clearCarsBtn   = document.getElementById('cg-clear-cars-btn');
    const activeCountEl  = document.getElementById('cg-active-count');
    const maxCountEl     = document.getElementById('cg-max-count');
    const optButtons     = Array.from(document.querySelectorAll('.cg-opt-btn'));

    const FAV_STORAGE_KEY = 'rs_cargun_favorites_v1';
    let favorites = new Set();
    try {
        const saved = JSON.parse(localStorage.getItem(FAV_STORAGE_KEY) || '[]');
        if (Array.isArray(saved)) favorites = new Set(saved);
    } catch (_) {}

    let isOpen      = false;
    let isArmed     = false;
    let showHud     = true;
    let activeCat   = 'all';
    let vehicles    = [];
    let categories  = [];
    let activeCount = 0;
    let maxActive   = 18;
    let currentState = {
        model: 'adder',
        label: 'Adder',
        launchSpeed: 95,
        randomColor: true,
        spinShot: false,
        explodeHit: false,
        randomMode: false,
    };

    function saveFavorites() {
        try { localStorage.setItem(FAV_STORAGE_KEY, JSON.stringify(Array.from(favorites))); } catch (_) {}
    }

    function postNui(endpoint, payload) {
        const res = (typeof window.GetParentResourceName === 'function')
            ? window.GetParentResourceName()
            : 'rs-cargun';
        return fetch(`https://${res}/${endpoint}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=UTF-8' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function syncVisualState() {
        armedBadge.textContent = isArmed ? 'ARMED' : 'STANDBY';
        armedBadge.classList.toggle('is-armed', isArmed);
        powerBtn.classList.toggle('is-armed', isArmed);
        powerLed.classList.toggle('is-armed', isArmed);
        powerLbl.textContent = isArmed ? 'ON' : 'OFF';

        if (currentState.randomMode) {
            loadedName.textContent = activeCat === 'all' ? 'Random (Any Vehicle)' : `Random (${activeCat.toUpperCase()})`;
            loadedModel.textContent = 'CHAOS';
        } else {
            loadedName.textContent = currentState.label || currentState.model;
            loadedModel.textContent = currentState.model || '';
        }

        randomBtn.classList.toggle('is-on', !!currentState.randomMode);
        speedSlider.value = String(Math.round(currentState.launchSpeed || 95));
        speedVal.textContent = `${Math.round(currentState.launchSpeed || 95)} m/s`;

        activeCountEl.textContent = String(activeCount);
        maxCountEl.textContent = String(maxActive);

        optButtons.forEach((btn) => {
            const key = btn.dataset.opt;
            const on = !!currentState[key];
            btn.classList.toggle('is-on', on);
            if (key === 'randomColor') btn.textContent = on ? 'PAINT: RNG' : 'PAINT: STD';
            if (key === 'spinShot')    btn.textContent = on ? 'SPIN: ON' : 'SPIN: OFF';
            if (key === 'explodeHit')  btn.textContent = on ? 'BOOM: ON' : 'BOOM: OFF';
        });

        // Show compact corner HUD pill only when armed and drawer is closed
        const showPill = isArmed && showHud && !isOpen;
        hudPill.classList.toggle('hidden', !showPill);
        hudVehicle.textContent = currentState.randomMode ? 'RANDOM CHAOS' : (currentState.label || currentState.model);
        hudCount.textContent = `${activeCount}/${maxActive}`;
    }

    const catPrev = document.getElementById('cg-cat-prev');
    const catNext = document.getElementById('cg-cat-next');
    function updateCategoryArrows() {
        catPrev.disabled = categoriesEl.scrollLeft <= 1;
        catNext.disabled = categoriesEl.scrollLeft >= categoriesEl.scrollWidth - categoriesEl.clientWidth - 1;
    }
    function scrollCategories(direction) {
        categoriesEl.scrollLeft += direction * Math.max(80, categoriesEl.clientWidth * 0.75);
        updateCategoryArrows();
    }
    catPrev.addEventListener('click', () => scrollCategories(-1));
    catNext.addEventListener('click', () => scrollCategories(1));
    categoriesEl.addEventListener('scroll', updateCategoryArrows);
    window.addEventListener('resize', updateCategoryArrows);
    categoriesEl.addEventListener('wheel', (e) => {
        if (categoriesEl.scrollWidth <= categoriesEl.clientWidth) return;
        e.preventDefault();
        const delta = Math.abs(e.deltaX) > Math.abs(e.deltaY) ? e.deltaX : e.deltaY;
        categoriesEl.scrollLeft += delta * (e.deltaMode === 1 ? 24 : e.deltaMode === 2 ? categoriesEl.clientWidth : 1);
        updateCategoryArrows();
    }, { passive: false });
    categoriesEl.addEventListener('keydown', (e) => {
        if (e.key !== 'ArrowLeft' && e.key !== 'ArrowRight') return;
        const buttons = Array.from(categoriesEl.querySelectorAll('button'));
        const index = buttons.indexOf(document.activeElement);
        if (index < 0) return;
        e.preventDefault();
        const next = buttons[index + (e.key === 'ArrowRight' ? 1 : -1)];
        if (next) next.focus();
    });
    function renderCategories() {
        const previousScroll = categoriesEl.scrollLeft;
        categoriesEl.innerHTML = '';
        const list = [
            { id: 'all', label: 'All', count: vehicles.length },
            { id: 'favorites', label: '★ Favs', count: favorites.size },
            ...categories,
        ];

        list.forEach((c) => {
            const btn = document.createElement('button');
            btn.type = 'button';
            btn.className = 'cg-cat-pill' + (activeCat === c.id ? ' active' : '');
            btn.innerHTML = `<span>${c.label}</span><span class="cg-cat-cnt">${c.count}</span>`;
            btn.addEventListener('click', () => {
                activeCat = c.id;
                postNui('updateSetting', { key: 'randomCat', value: c.id === 'favorites' ? 'all' : c.id });
                renderCategories();
                const selected = categoriesEl.querySelector('.active');
                if (selected) selected.focus({ preventScroll: true });
                renderVehicles();
                syncVisualState();
            });
            categoriesEl.appendChild(btn);
        });
        categoriesEl.scrollLeft = previousScroll;
        const selected = categoriesEl.querySelector('.active');
        if (selected) {
            const strip = categoriesEl.getBoundingClientRect();
            const pill = selected.getBoundingClientRect();
            if (pill.left < strip.left) categoriesEl.scrollLeft += pill.left - strip.left;
            else if (pill.right > strip.right) categoriesEl.scrollLeft += pill.right - strip.right;
        }
        updateCategoryArrows();
    }

    function renderVehicles() {
        const q = (searchInput.value || '').trim().toLowerCase();
        searchClear.classList.toggle('hidden', q.length === 0);

        const filtered = vehicles.filter((v) => {
            if (activeCat === 'favorites' && !favorites.has(v.model)) return false;
            if (activeCat !== 'all' && activeCat !== 'favorites' && v.category !== activeCat) return false;
            if (!q) return true;
            return v.label.toLowerCase().includes(q)
                || v.model.toLowerCase().includes(q)
                || v.catLabel.toLowerCase().includes(q);
        });

        // Cap DOM nodes at 140 for instant 60 FPS filtering even with 800+ add-on vehicles
        const MAX_RENDER = 140;
        const shown = filtered.slice(0, MAX_RENDER);
        resultMeta.textContent = filtered.length > MAX_RENDER
            ? `Showing ${MAX_RENDER} of ${filtered.length} (refine search)`
            : `${filtered.length} vehicle${filtered.length === 1 ? '' : 's'}`;

        vehicleListEl.innerHTML = '';
        if (shown.length === 0) {
            vehicleListEl.innerHTML = '<div class="cg-empty">NO MATCHING VEHICLES</div>';
            return;
        }

        const frag = document.createDocumentFragment();
        shown.forEach((v) => {
            const isSel = !currentState.randomMode && currentState.model === v.model;
            const isFav = favorites.has(v.model);

            const row = document.createElement('div');
            row.className = 'cg-veh-row' + (isSel ? ' selected' : '');
            row.style.setProperty('--cat-col', v.color || '#38bdf8');

            const left = document.createElement('div');
            left.className = 'cg-veh-left';
            const nameEl = document.createElement('span');
            nameEl.className = 'cg-veh-name';
            nameEl.textContent = v.label;
            const subEl = document.createElement('span');
            subEl.className = 'cg-veh-sub';
            subEl.textContent = v.model;
            left.appendChild(nameEl);
            left.appendChild(subEl);

            const right = document.createElement('div');
            right.className = 'cg-veh-right';
            const tag = document.createElement('span');
            tag.className = 'cg-cat-tag';
            tag.textContent = v.catLabel.toUpperCase();

            const favBtn = document.createElement('button');
            favBtn.type = 'button';
            favBtn.className = 'cg-fav-btn' + (isFav ? ' is-fav' : '');
            favBtn.title = isFav ? 'Remove favorite' : 'Add to favorites';
            favBtn.textContent = isFav ? '★' : '☆';
            favBtn.addEventListener('click', (ev) => {
                ev.stopPropagation();
                if (favorites.has(v.model)) favorites.delete(v.model);
                else favorites.add(v.model);
                saveFavorites();
                renderCategories();
                renderVehicles();
            });

            right.appendChild(tag);
            right.appendChild(favBtn);
            row.appendChild(left);
            row.appendChild(right);

            row.addEventListener('click', () => {
                currentState.model = v.model;
                currentState.label = v.label;
                currentState.randomMode = false;
                isArmed = true;
                postNui('selectVehicle', { model: v.model });
                syncVisualState();
                renderVehicles();
            });

            frag.appendChild(row);
        });
        vehicleListEl.appendChild(frag);
    }

    function closeDrawer() {
        isOpen = false;
        drawer.classList.add('hidden');
        syncVisualState();
        postNui('close', {});
    }

    // Event Listeners
    powerBtn.addEventListener('click', () => {
        isArmed = !isArmed;
        postNui('toggleArmed', { armed: isArmed });
        syncVisualState();
    });

    closeBtn.addEventListener('click', closeDrawer);

    randomBtn.addEventListener('click', () => {
        currentState.randomMode = !currentState.randomMode;
        if (currentState.randomMode) isArmed = true;
        postNui('updateSetting', { key: 'randomMode', value: currentState.randomMode });
        syncVisualState();
        renderVehicles();
    });

    searchInput.addEventListener('input', renderVehicles);
    searchClear.addEventListener('click', () => {
        searchInput.value = '';
        renderVehicles();
        searchInput.focus();
    });

    speedSlider.addEventListener('input', () => {
        const val = Number(speedSlider.value) || 95;
        currentState.launchSpeed = val;
        speedVal.textContent = `${val} m/s`;
        postNui('updateSetting', { key: 'launchSpeed', value: val });
    });

    optButtons.forEach((btn) => {
        btn.addEventListener('click', () => {
            const key = btn.dataset.opt;
            currentState[key] = !currentState[key];
            postNui('updateSetting', { key, value: currentState[key] });
            syncVisualState();
        });
    });

    clearCarsBtn.addEventListener('click', () => {
        postNui('clearVehicles', {});
    });

    document.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && isOpen) {
            closeDrawer();
        }
    });

    window.addEventListener('message', (e) => {
        const d = e.data || {};
        if (d.action === 'open') {
            isOpen      = true;
            isArmed     = !!d.armed;
            showHud     = d.showHud !== false;
            activeCount = Number(d.activeCount) || 0;
            maxActive   = Number(d.maxActive) || 18;
            if (d.state) currentState = Object.assign(currentState, d.state);
            if (Array.isArray(d.vehicles)) vehicles = d.vehicles;
            if (Array.isArray(d.categories)) categories = d.categories;
            if (d.minSpeed) speedSlider.min = String(d.minSpeed);
            if (d.maxSpeed) speedSlider.max = String(d.maxSpeed);

            drawer.classList.remove('hidden');
            renderCategories();
            renderVehicles();
            syncVisualState();
        } else if (d.action === 'close') {
            isOpen = false;
            drawer.classList.add('hidden');
            syncVisualState();
        } else if (d.action === 'syncState') {
            isArmed     = !!d.armed;
            showHud     = d.showHud !== false;
            activeCount = Number(d.activeCount) || 0;
            maxActive   = Number(d.maxActive) || 18;
            if (d.state) currentState = Object.assign(currentState, d.state);
            syncVisualState();
        }
    });
})();
