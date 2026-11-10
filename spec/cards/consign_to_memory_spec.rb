# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Cards::ConsignToMemory do
  include_context "two player game"

  before { go_to_main_phase! }

  let(:consign) { Card("Consign To Memory", owner: p1) }

  it "counters a colorless spell" do
    p1.add_mana(red: 2)
    p1.cast(card: Card("Rakdos Signet", owner: p1)) { |a| a.pay_mana(generic: { red: 2 }) }
    signet_spell = game.stack.spells.first

    p1.add_mana(blue: 1)
    p1.cast(card: consign) { |a| a.pay_mana(blue: 1).targeting(signet_spell) }
    game.stack.resolve!

    expect(game.stack.spells).to be_empty
    expect(p1.graveyard.cards.map(&:name)).to include("Rakdos Signet")
  end

  it "cannot target a coloured spell" do
    p1.add_mana(red: 1)
    p1.cast(card: Card("Shock", owner: p1)) { |a| a.pay_mana(red: 1).targeting(p2) }

    expect(consign.target_choices).to be_empty
  end

  it "counters a triggered ability" do
    ResolvePermanent("Skyscanner", owner: p2, settle: false)
    game.check_state_based_actions!
    trigger = game.stack.abilities.grep(Magic::TriggeredAbility).first
    expect(trigger).not_to be_nil
    expect(consign.target_choices).to include(trigger)

    p1.add_mana(blue: 1)
    p1.cast(card: consign) { |a| a.pay_mana(blue: 1).targeting(trigger) }
    game.stack.resolve!

    expect(game.stack.abilities).to be_empty
    expect(p2.hand.cards.count).to eq(7)
  end

  it "cannot target an activated ability" do
    igneous_cur = ResolvePermanent("Igneous Cur", owner: p2)
    p2.add_mana(red: 2)
    p2.activate_ability(ability: igneous_cur.activated_abilities.first) { _1.pay_mana(generic: { red: 1 }, red: 1) }

    expect(game.stack.abilities).not_to be_empty
    expect(consign.target_choices).to be_empty
  end

  it "costs {1} more for each replicate" do
    p1.add_mana(red: 2)
    p1.cast(card: Card("Rakdos Signet", owner: p1)) { |a| a.pay_mana(generic: { red: 2 }) }
    signet_spell = game.stack.spells.first

    p1.add_mana(blue: 2)
    expect do
      p1.cast(card: consign) do |a|
        a.replicate(2)
        a.pay_mana(blue: 1, generic: { blue: 1 }).targeting(signet_spell)
      end
    end.to raise_error(Magic::Costs::Mana::CannotPay)
  end

  it "copies itself once per replicate paid" do
    p1.add_mana(red: 2)
    p1.cast(card: Card("Rakdos Signet", owner: p1)) { |a| a.pay_mana(generic: { red: 2 }) }
    signet_spell = game.stack.spells.first

    p1.add_mana(blue: 3)
    p1.cast(card: consign) do |a|
      a.replicate(2)
      a.pay_mana(blue: 1, generic: { blue: 2 }).targeting(signet_spell)
    end

    expect(game.stack.first).to be_a(Magic::TriggeredAbility::Replicate)
    expect(game.choices).to be_empty

    game.stack.resolve_top!
    expect(game.choices.first).to be_a(Magic::Choice::MayCopyTargets)
  end
end
