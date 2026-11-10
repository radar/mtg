# frozen_string_literal: true

require "spec_helper"
require_relative "card_parser_helpers"

# Rules::Trigger "if you gained life this turn" end step + Effects::CopyNewTokensWithBlessing.
RSpec.describe "CardParser generated gained-life end step token trigger" do
  include CardParserHelpers
  include_context "two player game"

  before { go_to_main_phase! }

  let!(:card_class) do
    load_card(<<~TEXT)
      Test Pride {W}
      Creature — Cat
      At the beginning of your end step, if you gained life this turn, create a 1/1 white Cat creature token. Then if you have the city's blessing, for each token you control that entered this turn, create a token that's a copy of it.
      1/1
    TEXT
  end
  let!(:pride) { ResolvePermanent(card_class.name.split("::").last, owner: p1) }

  def cats = p1.creatures.select { _1.name == "Cat" }

  def end_turn!
    current_turn.end!
    game.settle!
  end

  it "creates a Cat only if you gained life" do
    end_turn!
    expect(cats).to be_empty
  end

  it "creates one Cat when you gained life" do
    p1.gain_life(1)
    end_turn!
    expect(cats.size).to eq(1)
  end

  it "copies the new token with the city's blessing" do
    9.times { ResolvePermanent("Forest", owner: p1) }
    p1.gain_life(1)
    end_turn!
    expect(cats.size).to eq(2)
  end
end
