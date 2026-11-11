# frozen_string_literal: true

require "spec_helper"

RSpec.describe "As long as ~ is attached to a creature, the first time you would create one or more tokens each turn, you may instead create that many tokens that are copies of equipped creature." do
  include_context "two player game"

  let(:text) do
    "Parsed Token Crown {4}\nArtifact — Equipment\n" \
      "As long as ~ is attached to a creature, the first time you would create one or more tokens each turn, you may instead create that many tokens that are copies of equipped creature.\nEquip {2}\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedTokenCrown)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  before { go_to_main_phase! }

  let!(:crown) { ResolvePermanent("Parsed Token Crown", owner: p1) }
  let!(:courser) { ResolvePermanent("Courser Of Kruphix", owner: p1) }

  def make_tokens(amount = 1)
    courser.trigger_effect(:create_token, token_class: Magic::Cards::Kinbinding::KithkinToken, amount:)
    game.settle!
  end

  def tokens_named(name) = p1.creatures.select { _1.token? && _1.name == name }

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "creates ordinary tokens while unattached" do
    make_tokens

    expect(tokens_named("Kithkin").size).to eq(1)
  end

  context "attached to a creature" do
    before { crown.attach_to!(courser) }

    it "creates that many copies of the equipped creature instead" do
      make_tokens(3)

      expect(tokens_named("Kithkin")).to be_empty
      expect(tokens_named("Courser of Kruphix").size).to eq(3)
    end

    it "only replaces the first time each turn" do
      make_tokens
      make_tokens

      expect(tokens_named("Kithkin").size).to eq(1)
      expect(tokens_named("Courser of Kruphix").size).to eq(1)
    end
  end
end
