# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "\"If an effect would put one or more counters on a permanent you control, it puts twice that many ...\"" do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Season {4}{G}\nEnchantment\n" \
      "If an effect would create one or more tokens under your control, it creates twice that many of those tokens instead.\n" \
      "If an effect would put one or more counters on a permanent you control, it puts twice that many of those counters on that permanent instead.\n"
  end

  before do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
    load_card(text)
    go_to_main_phase!
  end

  it "keeps both doublers in one replacement_effects method" do
    expect(generate(text)).to include(
      "def replacement_effects = [*{ Effects::CreateToken => ReplacementEffect::TokenDoubler }, " \
      "*[ReplacementEffect::CountersOnYourPermanentsDoubler].flat_map(&:registrations)]"
    )
  end

  it "doubles counters on its controller's permanents and tokens they create, not the opponent's, until it leaves" do
    season = ResolvePermanent("Parsed Season", owner: p1)
    elves = ResolvePermanent("Wood Elves", owner: p1)
    opponent_elves = ResolvePermanent("Wood Elves", owner: p2)

    elves.trigger_effect(:add_counter, counter_type: Magic::Counters::Plus1Plus1, target: elves)
    elves.trigger_effect(:add_counter, counter_type: Magic::Counters::Plus1Plus1, target: opponent_elves)
    elves.trigger_effect(:create_token, token_class: Magic::Cards::FalconerAdept::BirdToken)

    expect(elves.counters.count).to eq(2)
    expect(opponent_elves.counters.count).to eq(1)
    expect(p1.creatures.by_name("Bird").count).to eq(2)

    season.destroy!
    game.settle!
    elves.trigger_effect(:add_counter, counter_type: Magic::Counters::Plus1Plus1, target: elves)

    expect(elves.counters.count).to eq(3)
  end
end
