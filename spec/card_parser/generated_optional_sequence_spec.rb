require "spec_helper"
require_relative "card_parser_helpers"

RSpec.describe "608.2c generated optional choices" do
  include CardParserHelpers
  include_context "two player game"

  before do
    go_to_main_phase!
    load_card("Parsed Branch {U}\nCreature — Bird\nWhen ~ enters, you may scry 1. Draw a card.\n1/1\n")
  end

  context "with priority" do
    let(:game) { Magic::Game.new(enforce_priority: true) }

    it "rejects swapped roles and keeps the opponent slot when the first target disappears" do
      load_card("Parsed Roles {U}\nCreature — Bird\nWhen ~ enters, put a +1/+1 counter on target creature you control. Tap target creature an opponent controls.\n1/1\n")
      mine = ResolvePermanent("Grizzly Bears")
      theirs = ResolvePermanent("Grizzly Bears", owner: p2)
      ResolvePermanent("Parsed Roles")
      answer = Magic::Agents::FirstLegalAgent.new.resolve_choice(game, game.choices.first)
      expect(answer[:targets].map(&:controller)).to eq([p1, p2])
      expect { game.resolve_choice!(targets: [theirs, mine]) }.to raise_error(ArgumentError)
      game.resolve_choice!(targets: [mine, theirs])
      mine.destroy!
      2.times { game.pass_priority! }
      expect(theirs).to be_tapped
      expect(theirs.power).to eq(2)
    end

    it "does not draw when a later mandatory target is gone at resolution" do
      load_card("Parsed Claim {U}\nCreature — Bird\nWhen ~ enters, draw a card. Tap target creature an opponent controls.\n1/1\n")
      enemy = ResolvePermanent("Grizzly Bears", owner: p2)
      ResolvePermanent("Parsed Claim")
      enemy.destroy!
      expect { 2.times { game.pass_priority! } }.not_to change { p1.hand.count }
    end

    it "chooses a target before the optional decision and skips the decision if that target leaves" do
      load_card("Parsed Breaker {R}\nCreature — Bird\nWhen ~ enters, you may destroy target artifact.\n1/1\n")
      artifact = ResolvePermanent("Short Bow")
      ResolvePermanent("Short Bow", owner: p2)
      ResolvePermanent("Parsed Breaker")
      game.resolve_choice!(target: artifact)
      artifact.destroy!
      2.times { game.pass_priority! }
      expect(game.choices).to be_empty
      expect(game.stack).to be_empty
    end
  end

  it "waits for a scry before drawing and survives a save" do
    ResolvePermanent("Parsed Branch")
    expect { game.resolve_choice! }.not_to change { p1.hand.count }
    restored = Marshal.load(Marshal.dump(game))
    player = restored.players.first
    first, second = player.library.first(2)
    restored.resolve_choice!(bottom: [first])
    expect(player.hand).to include(second)
    expect(player.hand).not_to include(first)
  end

  it "draws immediately when the scry is declined" do
    ResolvePermanent("Parsed Branch")
    expect { game.skip_choice! }.to change { p1.hand.count }.by(1)
  end

  it "delays life gain until the optional draw and discard have finished" do
    load_card("Parsed Exchange {B}\nCreature — Bird\nWhen ~ dies, you may draw a card. If you do, discard a card. You gain 1 life.\n1/1\n")
    ResolvePermanent("Parsed Exchange").destroy!
    game.settle!
    expect { game.resolve_choice! }.not_to change { p1.life }
    expect { game.resolve_choice!(card: p1.hand.first) }.to change { p1.life }.by(1)
  end
end
