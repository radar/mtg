# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "{R}: Target creature you control gains trample until end of turn. If this is the third time this ability has resolved this turn, add {R}{R}{R}{R}." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    <<~TEXT
      Parsed Spark Seeker {1}{R}
      Creature — Elemental
      {R}: Target creature you control gains trample until end of turn. If this is the third time this ability has resolved this turn, add {R}{R}{R}{R}.
      2/1
    TEXT
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  let!(:seeker) { ResolvePermanent("Parsed Spark Seeker", owner: p1) }

  def activate!
    p1.add_mana(red: 1)
    p1.activate_ability(ability: seeker.activated_abilities.first) do |a|
      a.targeting(seeker)
      a.pay_mana(red: 1)
    end
    game.stack.resolve!
    game.settle!
  end

  it "grants trample" do
    activate!

    expect(seeker).to have_keyword(:trample)
  end

  it "adds no mana the first or second time" do
    2.times { activate! }

    expect(p1.mana_pool[:red]).to eq(0)
  end

  it "adds {R}{R}{R}{R} the third time" do
    3.times { activate! }

    expect(p1.mana_pool[:red]).to eq(4)
  end

  it "adds the mana only once, not on the fourth time" do
    4.times { activate! }

    expect(p1.mana_pool[:red]).to eq(4)
  end
end
