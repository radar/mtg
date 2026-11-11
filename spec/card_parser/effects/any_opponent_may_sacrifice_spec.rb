# frozen_string_literal: true

require "spec_helper"
require_relative "../card_parser_helpers"

RSpec.describe "At the beginning of each combat, any opponent may sacrifice a creature of their choice. If a player does, tap ~ and put a +1/+1 counter on it." do
  include CardParserHelpers
  include_context "two player game"

  let(:text) do
    "Parsed Desecration Demon {2}{B}{B}\nCreature — Demon\nFlying\n" \
      "At the beginning of each combat, any opponent may sacrifice a creature of their choice. " \
      "If a player does, tap this creature and put a +1/+1 counter on it.\n6/6\n"
  end

  before { load_card(text) }

  let!(:demon) { ResolvePermanent("Parsed Desecration Demon", owner: p1) }

  def counters = demon.counters.of_type(Magic::Counters::Plus1Plus1).count

  def begin_combat
    current_turn.beginning_of_combat!
    game.settle!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  context "when the opponent has a creature" do
    let!(:bears) { ResolvePermanent("Grizzly Bears", owner: p2) }

    it "lets the opponent sacrifice one to tap the demon and grow it" do
      go_to_main_phase!
      begin_combat
      choice = game.choices.last
      expect(choice.chooser).to eq(p2)

      game.resolve_choice!(sacrifice: bears)
      expect(bears.card.zone).to be_graveyard
      expect(demon).to be_tapped
      expect(counters).to eq(1)
    end

    it "does nothing when the opponent declines" do
      go_to_main_phase!
      begin_combat
      game.skip_choice!
      expect(bears.zone).to be_battlefield
      expect(demon).not_to be_tapped
      expect(counters).to eq(0)
    end

    it "triggers at the opponent's combat too" do
      go_to_main_phase_for!(p2)
      begin_combat
      expect(game.choices.last.chooser).to eq(p2)
    end
  end

  it "asks nobody when the opponent has no creatures" do
    go_to_main_phase!
    begin_combat
    expect(game.choices).to be_empty
    expect(demon).not_to be_tapped
  end
end
