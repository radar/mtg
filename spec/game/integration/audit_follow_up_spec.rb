# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Rules audit follow-up" do
  include_context "two player game"
  let(:game) do |example|
    seats = Array.new(example.metadata.fetch(:extra, 0)) { |i| Magic::Player.new(name: "Extra #{i}") }
    Magic::Game.new(players: seats, enforce_priority: true).tap do |g|
      seats.each { |player| 14.times { player.library.add(Magic::Cards::Forest.new(game: g, owner: player)) } }
    end
  end
  before { go_to_main_phase! }

  describe "733.1" do
    it "restores a discard, history and zone identity after invalid mana, then allows a retry" do
      spell = Card("Unexpected Windfall")
      fodder = Card("Island")
      p1.hand.add(spell)
      p1.hand.add(fodder)
      p1.add_mana(red: 2, green: 2)
      history = current_turn.events.dup
      cards = p1.hand.to_a.dup
      version = fodder.zone_version
      expect do
        p1.cast(card: spell) do |action|
          action.pay_discard(fodder)
          action.pay_mana(generic: { red: 2 }, red: 2)
        end
      end.to raise_error(Magic::Player::UnpayableMana)
      expect(p1.hand.to_a).to eq(cards)
      expect(fodder.zone).to equal(p1.hand)
      expect(fodder.zone_version).to eq(version)
      expect(p1.graveyard).to be_empty
      expect(current_turn.events).to eq(history)
      expect(game.pending_triggers).to be_empty
      p1.cast(card: spell) { |action| action.pay_discard(fodder); action.auto_pay_mana }
      expect(fodder.zone).to equal(p1.graveyard)
    end

    it "undoes tap and sacrifice costs and restores subscriptions when activation fails" do
      stone = ResolvePermanent("Stone of Erech")
      ability = stone.activated_abilities.first
      listeners = game.event_listeners.dup
      p1.add_mana(green: 2)
      expect do
        p1.activate_ability(ability: ability) { _1.targeting(p2) }
      end.to raise_error(Magic::Costs::Mana::OutstandingBalance)
      expect(game.battlefield).to include(stone)
      expect(stone).not_to be_tapped
      expect(stone.zone).to equal(game.battlefield)
      expect(game.event_listeners).to eq(listeners)
      expect(p1.graveyard).to be_empty
      expect(game.stack).to be_empty
    end

    it "removes a death trigger and restores paid life when a later payment fails" do
      ResolvePermanent("Blood Artist")
      dog = ResolvePermanent("Selfless Savior")
      before_life = p1.life
      expect do
        p1.activate_ability(ability: dog.activated_abilities.first) do |action|
          action.pay_self_sacrifice
          expect(game.pending_triggers).not_to be_empty
          Magic::Costs::PayLife.new(dog, amount: 2).finalize!(p1)
          expect(p1.life).to eq(before_life - 2)
          p1.pay_mana(red: 1)
        end
      end.to raise_error(Magic::Player::UnpayableMana)
      expect(game.pending_triggers).to be_empty
      expect(game.battlefield).to include(dog)
      expect(p1.life).to eq(before_life)
    end

    it "reverses a nested mana activation and its tap when the cast fails" do
      land = ResolvePermanent("Forest")
      spell = Card("Grizzly Bears")
      p1.hand.add(spell)
      expect do
        p1.cast(card: spell) do |action|
          p1.activate_ability(ability: land.activated_abilities.first)
          expect(land).to be_tapped
          action.auto_pay_mana
        end
      end.to raise_error(Magic::Costs::Mana::CannotPay)
      expect(land).not_to be_tapped
      expect(p1.mana_pool.values.sum).to eq(0)
      expect(current_turn.actions).to be_empty
    end

    it "keeps a library reveal visible when an action cannot be reversed" do
      card = p1.library.first
      spell = Card("Lightning Bolt")
      p1.hand.add(spell)
      expect do
        p1.cast(card: spell) { card.reveal!; raise ArgumentError, "abort" }
      end.to raise_error(ArgumentError, "abort")
      expect(card).to be_revealed
    end
  end

  describe "613.8" do
    it "uses copied static abilities after control of the controlling Aura changes" do
      target = ResolvePermanent("Grizzly Bears")
      aura = ResolvePermanent("Grizzly Bears")
      other = ResolvePermanent("Grizzly Bears", owner: p2)
      target.become_copy_until_eot!(Card("Glorious Anthem"))
      target.gain_control_while_attached!(aura)
      aura.gain_control_until_eot!(p2)
      game.tick!
      expect(target.controller).to equal(p2)
      expect(other.power).to eq(3)
      expect(aura.power).to eq(3)
    end

    it "keeps the same affected objects across layers even after the type condition becomes false" do
      source = ResolvePermanent("Grizzly Bears")
      setting = Class.new(Magic::Abilities::Static::CharacteristicSetting) do
        sets_types Magic::Types::Creature, Magic::Types::Artifact
        sets_colors :blue
        sets_base_power_and_toughness 5, 6
        def applies_to?(p) = p == source && !p.artifact?
      end
      allow(source).to receive(:static_abilities).and_return([setting.new(source: source)])
      game.tick!
      expect(source).to be_artifact
      expect(source.colors).to eq([:blue])
      expect([source.power, source.toughness]).to eq([5, 6])
      expect([source.base_power, source.base_toughness]).to eq([5, 6])
    end

    it "applies a characteristic-defining ability before an older base setter" do
      bear = ResolvePermanent("Grizzly Bears")
      bear.modify_base_power(6)
      bear.modify_base_toughness(7)
      bear.become_copy_until_eot!(Card("Burrowguard Mentor"))
      bear.modify_power(1)
      bear.switch_power_and_toughness!
      game.tick!
      expect([bear.base_power, bear.base_toughness]).to eq([6, 7])
      expect([bear.power, bear.toughness]).to eq([7, 7])
    end

    it "orders keyword counters around ability loss and refreshes their timestamps" do
      bear = ResolvePermanent("Grizzly Bears")
      bear.add_counter(Magic::Counters::Flying)
      bear.lose_all_abilities!
      expect(bear).not_to be_flying
      bear.add_counter(Magic::Counters::Flying)
      expect(bear).to be_flying
      bear.remove_counter(counter_type: Magic::Counters::Flying)
      expect(bear).to be_flying
    end

    it "orders color, keyword and power dependencies and resets them on the next pass" do
      first = ResolvePermanent("Grizzly Bears")
      second = ResolvePermanent("Grizzly Bears")
      color = Class.new(Magic::Abilities::Static::CharacteristicSetting) do
        sets_colors :black
        def applies_to?(p) = p == source && battlefield.any? { _1.colors.include?(:blue) }
      end
      keyword = Class.new(Magic::Abilities::Static::KeywordGrant) do
        keyword_grants Magic::Cards::Keywords::TRAMPLE
        def applies_to?(p) = p == source && battlefield.any?(&:flying?)
      end
      boost = Class.new(Magic::Abilities::Static::PowerAndToughnessModification) do
        modify power: 1, toughness: 1
        def applies_to?(p) = p == source && battlefield.any? { _1.power >= 5 }
      end
      effects = [color, keyword, boost].map { _1.new(source: first) }
      allow(first).to receive(:static_abilities).and_return(effects)
      second.change_colors!([:blue])
      second.grant_keyword(Magic::Cards::Keywords::FLYING)
      second.modify_power(3)
      game.tick!
      expect(first.colors).to eq([:black])
      expect(first).to be_trample
      expect(first.power).to eq(3)
      second.modifiers.clear
      game.tick!
      expect(first.colors).not_to include(:black)
      expect(first).not_to be_trample
      expect(first.power).to eq(2)
    end
  end

  describe "800.4", extra: 1 do
    it "declines a departing opponent's payment and applies the unpaid effect exactly once" do
      actor = ResolvePermanent("Mystic Remora")
      choice = Magic::Cards::MysticRemora::PayOrDrawChoice.new(actor: actor, player: p2)
      game.choices.add(choice)
      expect { p2.lose!(conceded: true) }.to change { p1.hand.count }.by(1)
      expect(game.choices).to be_empty
    end

    it "passes a rule decision to the next remaining player" do
      choice = Class.new(Magic::Choice) { def chooser = actor }.new(actor: p2)
      game.choices.add(choice)
      p2.lose!(conceded: true)
      expect(game.choices.first.chooser).to equal(game.player_after(p2))
    end

    it "assigns an opponent decision to the only other opponent" do
      actor = ResolvePermanent("Grizzly Bears")
      choice = Magic::Cards::CombustibleGearhulk::DrawOrMillChoice.new(actor: actor, opponent: p2)
      game.choices.add(choice)
      p2.lose!(conceded: true)
      expect(game.choices.first.chooser).to equal(game.opponents(p1).first)
      expect { game.resolve_choice! }.to change { p1.hand.count }.by(3)
    end

    it "lets the controller select a remaining opponent and preserves the pending effect", extra: 2 do
      actor = ResolvePermanent("Grizzly Bears")
      choice = Magic::Cards::CombustibleGearhulk::DrawOrMillChoice.new(actor: actor, opponent: p2)
      game.choices.add(choice)
      p2.lose!(conceded: true)
      expect(game.choices.first.chooser).to equal(p1)
      expect { game.skip_choice! }.to raise_error(ArgumentError)
      expect { game.resolve_choice!(target: p1) }.to raise_error(ArgumentError)
      selected = game.opponents(p1).last
      game.resolve_choice!(target: selected)
      expect(game.choices.first.chooser).to equal(selected)
      restored = Marshal.load(Marshal.dump(game))
      expect(restored.choices.first.chooser.name).to eq(selected.name)
      expect { game.resolve_choice! }.to change { p1.hand.count }.by(3)
    end

    it "declines a cost queued after the payer left without blocking other choices" do
      actor = ResolvePermanent("Mystic Remora")
      p2.lose!(conceded: true)
      waiting = Magic::Choice::Scry.new(actor: actor)
      game.choices.add(waiting)
      payment = Magic::Cards::MysticRemora::PayOrDrawChoice.new(actor: actor, player: p2)
      expect { game.choices.add(payment) }.to change { p1.hand.count }.by(1)
      expect(game.choices.to_a).to eq([waiting])
    end

    it "removes a suspended spell when the caster leaves and restores priority" do
      spell = Card("Opt")
      p1.hand.add(spell)
      p1.add_mana(blue: 1)
      p1.cast(card: spell) { _1.auto_pay_mana }
      game.remaining_players.size.times { game.pass_priority! }
      expect(game.choices).not_to be_empty
      p1.lose!(conceded: true)
      expect(game.choices).to be_empty
      expect(spell.zone).to be_nil
      expect(game.priority_player).to equal(game.player_after(p1))
    end
  end
end
