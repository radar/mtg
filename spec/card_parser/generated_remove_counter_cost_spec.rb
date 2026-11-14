# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# "Remove N <kind> counters from ~: It ..." — removing counters from the source as an activation cost, with an
# effect that opens with a pronoun for ~.
RSpec.describe "CardParser generated remove-counter activation costs" do
  include CardParserHelpers
  include_context "two player game"

  def plus_ones(permanent) = permanent.counters.of_type(Magic::Counters::Plus1Plus1).count

  context "with Sawtooth Thresher's pump" do
    before do
      load_card(<<~TEXT)
        Sawtooth Thresher {6}
        Artifact Creature — Construct
        Remove two +1/+1 counters from this creature: It gets +4/+4 until end of turn.
        1/1
      TEXT
    end

    let!(:thresher) { ResolvePermanent("Sawtooth Thresher") }

    it "removes two +1/+1 counters to give itself +4/+4" do
      thresher.add_counter(Magic::Counters::Plus1Plus1, amount: 3)
      p1.activate_ability(ability: thresher.activated_abilities.first)
      game.stack.resolve!

      expect(plus_ones(thresher)).to eq(1)
      expect(thresher.power).to eq(6)
      expect(thresher.toughness).to eq(6)
    end

    it "can't be activated with fewer than two counters" do
      thresher.add_counter(Magic::Counters::Plus1Plus1, amount: 1)
      action = Magic::Actions::ActivateAbility.new(game:, player: p1, ability: thresher.activated_abilities.first)

      expect(action.can_be_activated?(p1)).to eq(false)
    end
  end

  context "with Fire Nation Turret's fifty charge counters" do
    before do
      load_card(<<~TEXT)
        Fire Nation Turret {2}{R}
        Artifact
        Remove fifty charge counters from this artifact: It deals 50 damage to any target.
      TEXT
    end

    let!(:turret) { ResolvePermanent("Fire Nation Turret") }

    it "removes fifty charge counters and deals 50 damage" do
      turret.add_counter(Magic::Counters["charge"], amount: 50)
      p1.activate_ability(ability: turret.activated_abilities.first) { _1.targeting(p2) }
      game.stack.resolve!

      expect(p2.life).to eq(-30)
      expect(turret.counters.of_type(Magic::Counters["charge"]).count).to eq(0)
    end
  end

  context "with Cryptic Trilobite's restricted mana" do
    before do
      go_to_main_phase!
      load_card(<<~TEXT)
        Cryptic Trilobite {X}{X}
        Creature — Trilobite
        Remove a +1/+1 counter from this creature: Add {C}{C}. Spend this mana only to activate abilities.
        0/0
      TEXT
    end

    let!(:trilobite) { ResolvePermanent("Cryptic Trilobite") }

    before do
      trilobite.add_counter(Magic::Counters::Plus1Plus1, amount: 2)
      p1.activate_ability(ability: trilobite.activated_abilities.first)
    end

    it "removes a counter for two restricted colorless mana" do
      expect(plus_ones(trilobite)).to eq(1)
      expect(p1.restricted_mana.map(&:color)).to eq(%i[colorless colorless])
      expect(p1.mana_pool.values.sum).to eq(0)
    end

    it "pays to activate an ability, but not for a spell" do
      ring = Card("Sol Ring", owner: p1)
      p1.hand.add(ring)
      cast = Magic::Actions::Cast.new(card: ring, player: p1, game: game)
      expect(cast.mana_cost.can_pay?(p1)).to eq(false)

      curator = ResolvePermanent("Keen Eyed Curator", owner: p1)
      target = Card("Grizzly Bears", owner: p2)
      p2.graveyard.add(target)
      p1.activate_ability(ability: curator.activated_abilities.first) do
        _1.targeting(target)
        _1.pay_mana(generic: { colorless: 1 })
      end
      expect(p1.restricted_mana.size).to eq(1)
    end
  end

  it "reads He and She as ~ too" do
    rule = Magic::CardParser::Rules::ActivatedAbility.parse("Remove two +1/+1 counters from ~: He gains indestructible until end of turn.")
    expect(rule.class_source("A")).to include("Remove 2 +1/+1 counters from {this}", "source")
  end
end
