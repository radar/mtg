# frozen_string_literal: true

require "spec_helper"

# 603.12: "When you do, <targeted effect>" is a reflexive triggered ability. It triggers while its parent resolves,
# goes on the stack the next time a player would receive priority, and takes its target then (603.3d). Players can
# respond to it.
RSpec.describe "Reflexive triggered abilities (603.12)" do
  include_context "two player game"
  let(:game) { Magic::Game.new(enforce_priority: true) }

  before { go_to_main_phase! }

  def pass_round = game.players.size.times { game.pass_priority! }

  def forage_with_food
    Magic::Tokens::Food.new(game: game, owner: p1).resolve!
    ResolvePermanent("Curious Forager", owner: p1)
    pass_round if game.choices.empty?
    game.resolve_choice!
    game.resolve_choice!(payment: p1.permanents.find { _1.name == "Food" })
  end

  it "puts Curious Forager's return on the stack with its target, where it can lose that target" do
    bow = Card("Short Bow", owner: p1).tap { p1.graveyard.add(_1) }
    bears = Card("Grizzly Bears", owner: p1).tap { p1.graveyard.add(_1) }
    forage_with_food
    game.tick!

    expect(game.choices.last).to be_a(Magic::Choice::TriggerTarget)
    game.resolve_choice!(target: bow)
    expect(game.stack.map(&:class)).to eq([Magic::TriggeredAbility::Reflexive])

    # A response removes the target, so the trigger does nothing (608.2b).
    bow.exile!
    pass_round

    expect(p1.hand.cards).not_to include(bow)
    expect(p1.hand.cards).not_to include(bears)
  end

  it "doesn't trigger without a legal target" do
    forage_with_food
    game.tick!

    expect(game.choices).to be_empty
    expect(game.stack).to be_empty
  end
end
