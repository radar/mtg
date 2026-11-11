# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "{1}: Add one mana of any color. ~ becomes that color until end of turn. Activate only once each turn." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Chameleon Scarecrow {2}
      Artifact Creature — Scarecrow
      {1}: Add one mana of any color. ~ becomes that color until end of turn. Activate only once each turn.
      1/3
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:scarecrow) { ResolvePermanent("Parsed Chameleon Scarecrow", owner: p1) }
  let(:ability) { scarecrow.activated_abilities.first }

  def activate(color)
    p1.add_mana(green: 1)
    p1.activate_ability(ability:) do
      _1.pay_mana(generic: { green: 1 })
      _1.choose(color)
    end
    game.stack.resolve!
  end

  it "adds one mana of the chosen color and becomes that color until end of turn" do
    expect(scarecrow).to be_colorless

    activate(:blue)

    expect(p1.mana_pool[:blue]).to eq(1)
    expect(scarecrow.colors).to eq([:blue])

    current_turn.end!
    current_turn.cleanup!
    expect(scarecrow).to be_colorless
  end

  it "can be activated only once each turn" do
    activate(:red)

    p1.add_mana(green: 1)
    expect { p1.activate_ability(ability:) { _1.pay_mana(generic: { green: 1 }) } }.to raise_error(Magic::IllegalAction)
  end
end
