# frozen_string_literal: true

require "spec_helper"

RSpec.describe "{T}: Add {C}. If a card is exiled with ~, add {C}{C} instead." do
  include_context "two player game"

  let(:text) { "Parsed Reliquary\nLand\n{T}: Add {C}. If a card is exiled with ~, add {C}{C} instead.\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedReliquary)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:land) { ResolvePermanent("Parsed Reliquary", owner: p1) }

  def tap_for_mana
    p1.activate_ability(ability: land.activated_abilities.first)
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "adds {C} with no exiled card" do
    tap_for_mana

    expect(p1.mana_pool[:colorless]).to eq(1)
  end

  it "adds {C}{C} with an exiled card" do
    card = Card("Chromatic Orrery", owner: p1)
    p1.hand.add(card)
    land.exile_with_this!(card)
    game.settle!
    tap_for_mana

    expect(p1.mana_pool[:colorless]).to eq(2)
  end
end
